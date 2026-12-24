class GameDailyCollectionRun < ApplicationRecord
  belongs_to :game_source_profile
  enum :status, { pending: "pending", running: "running", succeeded: "succeeded", skipped: "skipped", failed: "failed" }, validate: true
  validates :collection_date, :collector, presence: true
  validates :collector, uniqueness: { scope: [:game_source_profile_id, :collection_date] }
end
