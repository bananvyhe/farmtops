module GameIntelligence
  class LatestSteamStats
    METRICS = {
      players: "steam.current_players",
      reviews: "steam.reviews_total",
      positive: "steam.reviews_positive",
      negative: "steam.reviews_negative"
    }.freeze

    def initialize(game:)
      @game = game
    end

    def call
      return unless @game

      scope = GameMetricObservation.joins(:game_metric_definition, game_source_profile: :game_data_source)
        .where(game_source_profiles: { game_id: @game.id }, game_data_sources: { key: "steam" })
        .order(observed_at: :desc, id: :desc)
      observations = METRICS.filter_map do |name, key|
        row = scope.where(game_metric_definitions: { key: key }).first
        [name, row] if row
      end.to_h
      return if observations.empty?

      observations.transform_values { |row| row.value.to_i }
        .merge(observed_at: observations.values.map(&:observed_at).max)
    end
  end
end
