class GameMetricObservation < ApplicationRecord
  belongs_to :game_source_profile
  belongs_to :game_metric_definition

  validates :value, numericality: true
  validates :observed_at, presence: true,
    uniqueness: { scope: [:game_source_profile_id, :game_metric_definition_id] }
end
