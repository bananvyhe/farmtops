class GameSnapshot < ApplicationRecord
  belongs_to :game
  has_many :news_game_snapshots, dependent: :destroy

  validates :captured_at, presence: true, uniqueness: { scope: :game_id }
end
