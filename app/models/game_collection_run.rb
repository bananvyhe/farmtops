class GameCollectionRun < ApplicationRecord
  belongs_to :news_article
  belongs_to :game_source_profile

  enum :status, { pending: "pending", running: "running", succeeded: "succeeded", failed: "failed" }, validate: true
  validates :collector, presence: true, uniqueness: { scope: [:news_article_id, :game_source_profile_id] }
end
