class GameReviewExcerpt < ApplicationRecord
  belongs_to :game_source_profile

  validates :external_id, presence: true, uniqueness: { scope: :game_source_profile_id }
  validates :excerpt, :reviewed_at, presence: true
  validates :positive, inclusion: { in: [true, false] }
end
