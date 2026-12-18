class GameSteamLookup < ApplicationRecord
  belongs_to :game

  enum :status, { matched: "matched", not_found: "not_found", ambiguous: "ambiguous", failed: "failed" }, validate: true
  validates :game_id, uniqueness: true
  validates :searched_at, presence: true
end
