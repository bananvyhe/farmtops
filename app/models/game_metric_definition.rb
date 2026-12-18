class GameMetricDefinition < ApplicationRecord
  has_many :game_metric_observations, dependent: :restrict_with_exception

  validates :key, presence: true, uniqueness: true
  validates :name, :unit, presence: true
end
