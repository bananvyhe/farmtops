module GameIntelligence
  class RecognizeGameJob
    include Sidekiq::Job

    def perform(review_id)
      review = GameMatchReview.find_by(id: review_id)
      return unless review

      claimed = review.with_lock do
        next false unless review.pending? && !review.ambiguous? && review.recognition_requested_at && !review.recognition_finished_at
        next false if review.recognition_error.to_s.start_with?("News::GameIdentification::Error:")

        if review.recognition_started_at && review.recognition_started_at > 1.hour.ago
          self.class.perform_in(1.hour, review.id)
          next false
        end

        review.update!(recognition_started_at: Time.current, recognition_error: nil)
        true
      end
      return unless claimed

      article = review.news_article
      News::ArticleGameIdentifier.new(article: article).call(raise_errors: true, retry_unknown: true)
      game = article.reload.news_article_game&.game
      review.with_lock do
        attributes = { recognition_finished_at: Time.current, recognition_error: nil }
        attributes.merge!(status: :resolved, resolved_game: game, reviewed_at: Time.current) if game && review.pending?
        review.update!(attributes)
      end
    rescue News::GameIdentification::Error => e
      review&.update!(recognition_started_at: nil, recognition_error: "#{e.class}: #{e.message}".truncate(2000)) if claimed
    rescue StandardError => e
      review&.update!(recognition_started_at: nil, recognition_error: "#{e.class}: #{e.message}".truncate(2000)) if claimed
      raise
    end
  end
end
