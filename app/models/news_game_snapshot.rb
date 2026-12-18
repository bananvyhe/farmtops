class NewsGameSnapshot < ApplicationRecord
  belongs_to :news_article
  belongs_to :game_snapshot

  validates :news_article_id, uniqueness: true
  validate :snapshot_matches_linked_game

  private

  def snapshot_matches_linked_game
    linked_game_id = news_article&.news_article_game&.game_id
    return if linked_game_id.blank? || game_snapshot.blank? || linked_game_id == game_snapshot.game_id

    errors.add(:game_snapshot, "must belong to the article's linked game")
  end
end
