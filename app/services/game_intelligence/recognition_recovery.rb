module GameIntelligence
  class RecognitionRecovery
    def call
      queued = 0
      GameMatchReview.pending.find_each do |review|
        next unless review.ambiguous?

        result = GameMatcher.new(article: review.news_article).refresh_review!(review)
        queued += 1 if result == :recognize && review.request_recognition!
      rescue StandardError => e
        Rails.logger.warn("[GameIntelligence::RecognitionRecovery] review #{review.id}: #{e.class} #{e.message}")
      end
      GameMatchReview.pending.where.not(recognition_requested_at: nil)
        .where("recognition_finished_at IS NOT NULL OR recognition_error LIKE ? OR recognition_requested_at < ?", "News::GameIdentification::Error:%", 1.hour.ago)
        .find_each do |review|
          queued += 1 if review.request_recognition!(recovery: true)
        rescue StandardError => e
          Rails.logger.warn("[GameIntelligence::RecognitionRecovery] review #{review.id}: #{e.class} #{e.message}")
        end
      { enqueued: queued }
    end
  end
end
