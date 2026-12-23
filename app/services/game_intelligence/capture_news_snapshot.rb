module GameIntelligence
  class CaptureNewsSnapshot
    def initialize(article:, game:)
      @article, @game = article, game
    end

    def call
      cutoff = [article.published_at || article.fetched_at, article.fetched_at].compact.min
      return unless cutoff

      NewsGameSnapshot.transaction do
        article.lock!
        existing = article.news_game_snapshot
        return existing if existing && existing.game_snapshot.game_id == game.id

        snapshot = GameSnapshot.find_or_create_by!(game: game, captured_at: cutoff) do |record|
          record.metrics = metrics_as_of(cutoff)
          record.metadata = { "basis" => "observations_at_or_before_publication" }
        end
        snapshot_link = existing || article.build_news_game_snapshot
        snapshot_link.update!(game_snapshot: snapshot)
        snapshot_link
      end
    end

    def capture_collection!
      NewsGameSnapshot.transaction do
        article.lock!
        existing = article.news_game_snapshot
        return existing if existing && existing.game_snapshot.game_id == game.id && existing.game_snapshot.metrics.present?

        captured_at = Time.current
        metrics = metrics_as_of(captured_at)
        return if metrics.empty?

        snapshot = GameSnapshot.create!(game: game, captured_at: captured_at, metrics: metrics,
          metadata: { "basis" => "collection_time" })
        (existing || article.build_news_game_snapshot).update!(game_snapshot: snapshot)
      end
    end

    private

    attr_reader :article, :game

    def metrics_as_of(cutoff)
      observations = GameMetricObservation.joins(:game_source_profile, :game_metric_definition)
        .includes(:game_metric_definition, game_source_profile: :game_data_source)
        .where(game_source_profiles: { game_id: game.id })
        .where("game_metric_observations.observed_at <= ?", cutoff)
        .order(observed_at: :desc, id: :desc)

      observations.each_with_object({}) do |observation, metrics|
        definition = observation.game_metric_definition
        source = observation.game_source_profile.game_data_source
        key = "#{source.key}:#{definition.key}"
        metrics[key] ||= {
          "value" => observation.value.to_s("F"),
          "unit" => definition.unit,
          "observed_at" => observation.observed_at.iso8601
        }
      end
    end
  end
end
