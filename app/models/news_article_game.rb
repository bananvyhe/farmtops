class NewsArticleGame < ApplicationRecord
  belongs_to :news_article
  belongs_to :game, optional: true

  validates :news_article_id, uniqueness: true
  validates :request_id, presence: true
  validates :identified_game_name, presence: true

  after_commit :enqueue_game_collection, on: [:create, :update], if: :saved_change_to_game_id?

  private

  def enqueue_game_collection
    GameIntelligence::DispatchJob.perform_async(news_article_id, game_id) if game_id.present?
  rescue StandardError => e
    Rails.logger.error("[GameIntelligence] Could not enqueue article #{news_article_id}: #{e.class}: #{e.message}")
  end
end
