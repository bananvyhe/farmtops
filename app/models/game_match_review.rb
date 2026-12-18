class GameMatchReview < ApplicationRecord
  belongs_to :news_article
  belongs_to :resolved_game, class_name: "Game", optional: true

  enum :status, { pending: "pending", resolved: "resolved", dismissed: "dismissed" }, validate: true
  validates :news_article_id, uniqueness: true

  def resolve!(game)
    with_lock do
      article_game = news_article.news_article_game || news_article.build_news_article_game
      article_game.update!(game: game, request_id: "review:#{id}", identified_game_name: game.name,
        slug: game.slug, confidence: 1, model: "manual", raw_response: {})
      update!(resolved_game: game, status: :resolved, reviewed_at: Time.current)
    end
  end
end
