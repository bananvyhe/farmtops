class GameMatchReview < ApplicationRecord
  belongs_to :news_article
  belongs_to :resolved_game, class_name: "Game", optional: true

  enum :status, { pending: "pending", resolved: "resolved", dismissed: "dismissed" }, validate: true
  validates :news_article_id, uniqueness: true
  after_create_commit :enqueue_recognition, if: :recognition_requested_at?

  def ambiguous?
    GameIntelligence::GameMatcher.ambiguous?(candidates)
  end

  def resolve!(game)
    with_lock do
      news_article.with_lock do
        article_game = news_article.news_article_game || news_article.build_news_article_game
        article_game.update!(game: game, request_id: "review:#{id}", identified_game_name: game.name,
          slug: game.slug, confidence: 1, model: "manual", raw_response: {})
      end
      update!(resolved_game: game, status: :resolved, reviewed_at: Time.current)
    end
  end

  def request_recognition!(recovery: false)
    queued = with_lock do
      next false unless pending? && !ambiguous? && news_article.news_article_game&.game_id.blank?
      next false if !recognition_finished_at && recognition_started_at && recognition_started_at > 1.hour.ago
      if recovery
        failed_service = recognition_error.to_s.start_with?("News::GameIdentification::Error:")
        stale_request = recognition_requested_at && !recognition_finished_at && recognition_requested_at < 1.hour.ago
        unknown_result = recognition_finished_at && news_article.news_article_game&.game_id.blank?
        next false unless recognition_requested_at && (unknown_result || (!recognition_finished_at && (failed_service || stale_request)))
      end

      update!(recognition_requested_at: Time.current, recognition_started_at: nil,
        recognition_finished_at: nil, recognition_error: nil)
      true
    end
    GameIntelligence::RecognizeGameJob.perform_async(id) if queued
    queued
  end

  private

  def enqueue_recognition
    GameIntelligence::RecognizeGameJob.perform_async(id)
  rescue StandardError => e
    Rails.logger.error("[GameIntelligence] Could not enqueue recognition #{id}: #{e.class}: #{e.message}")
  end
end
