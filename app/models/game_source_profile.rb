class GameSourceProfile < ApplicationRecord
  belongs_to :game
  belongs_to :game_data_source

  has_many :game_metric_observations, dependent: :destroy
  has_many :game_review_excerpts, dependent: :destroy
  has_many :game_collection_runs, dependent: :destroy
  has_many :game_daily_collection_runs, dependent: :destroy
  has_many :game_events, dependent: :nullify

  validates :external_id, presence: true, uniqueness: { scope: :game_data_source_id }
  validates :game_id, uniqueness: { scope: :game_data_source_id }
  validate :preserve_collected_identity, on: :update

  private

  def preserve_collected_identity
    return unless will_save_change_to_external_id? || will_save_change_to_game_id? || will_save_change_to_game_data_source_id?
    return unless game_metric_observations.exists? || game_events.exists? || game_review_excerpts.exists?

    errors.add(:external_id, "нельзя менять у профиля с сохранёнными данными")
  end
end
