class GameDataSource < ApplicationRecord
  has_many :game_source_profiles, dependent: :restrict_with_exception

  validates :key, presence: true, uniqueness: true
  validates :name, presence: true
end
