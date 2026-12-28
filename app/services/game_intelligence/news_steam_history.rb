module GameIntelligence
  class NewsSteamHistory
    METRICS = {
      players: "steam.current_players",
      reviews: "steam.reviews_total"
    }.freeze

    def initialize(game:, now: Time.current)
      @game = game
      @now = now.utc
    end

    def call
      return {} unless @game

      scope = GameMetricObservation.joins(:game_metric_definition, game_source_profile: :game_data_source)
        .where(game_source_profiles: { game_id: @game.id }, game_data_sources: { key: "steam" })
        .where(observed_at: (@now.beginning_of_day - 29.days)..@now)
      day = Arel.sql("date_trunc('day', game_metric_observations.observed_at)")
      METRICS.each_with_object({}) do |(name, key), history|
        rows = scope.where(game_metric_definitions: { key: key })
          .group(day).order(day)
          .pluck(day, Arel.sql("AVG(game_metric_observations.value)"))
        next if rows.size < 2

        history[name] = rows.map { |date, average| { date: date.to_date.iso8601, value: average.to_f.round(2) } }
      end
    end
  end
end
