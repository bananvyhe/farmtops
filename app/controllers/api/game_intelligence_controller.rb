module Api
  class GameIntelligenceController < BaseController
    def show
      game = Game.find(params[:game_id])
      series = game.game_source_profiles.includes(:game_data_source).flat_map do |profile|
        definitions = GameMetricDefinition.joins(:game_metric_observations)
          .where(game_metric_observations: { game_source_profile_id: profile.id }).distinct
        definitions.map do |definition|
          { source: profile.game_data_source.name, metric: definition.key, unit: definition.unit }.merge(
            GameIntelligence::MetricSeries.new(profile: profile, definition: definition, from: 90.days.ago, to: Time.current).call
          )
        end
      end
      render json: { game: { id: game.id, name: game.name, slug: game.slug }, series: series,
        activity: GameIntelligence::ActivitySummary.new(game: game).call,
        events: game.game_events.order(occurred_at: :desc).limit(20).map { |event|
          { kind: event.kind, occurred_at: event.occurred_at, title: event.metadata["title"], url: event.metadata["url"] }
        } }
    end
  end
end
