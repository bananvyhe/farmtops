class GameSourceProfile < ApplicationRecord
  belongs_to :game
  belongs_to :game_data_source

  has_many :game_metric_observations, dependent: :destroy
  has_many :game_review_excerpts, dependent: :destroy
  has_many :game_collection_runs, dependent: :destroy
  has_many :game_events, dependent: :nullify

  validates :external_id, presence: true, uniqueness: { scope: :game_data_source_id }
  validates :game_id, uniqueness: { scope: :game_data_source_id }
end
