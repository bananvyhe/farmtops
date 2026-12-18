class GameAlias < ApplicationRecord
  belongs_to :game

  before_validation { self.normalized_name = self.class.normalize(name) }
  validates :name, :normalized_name, presence: true
  validates :normalized_name, uniqueness: { scope: :game_id }

  def self.normalize(value)
    value.to_s.downcase.gsub(/[^\p{L}\p{N}]+/u, " ").squish
  end
end
