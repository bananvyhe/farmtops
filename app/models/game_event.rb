class GameEvent < ApplicationRecord
  belongs_to :game
  belongs_to :game_source_profile, optional: true

  validates :kind, :occurred_at, presence: true
  validates :external_id, uniqueness: { scope: :game_source_profile_id },
    if: -> { game_source_profile_id.present? && external_id.present? }
  validate :profile_belongs_to_game

  private

  def profile_belongs_to_game
    return if game_source_profile.blank? || game_source_profile.game_id == game_id

    errors.add(:game_source_profile, "must belong to the same game")
  end
end
