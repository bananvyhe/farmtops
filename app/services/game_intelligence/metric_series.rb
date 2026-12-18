module GameIntelligence
  class MetricSeries
    def initialize(profile:, definition:, from:, to:, expected_interval: nil)
      raise ArgumentError, "Invalid time range" unless from < to
      raise ArgumentError, "Invalid interval" if expected_interval && expected_interval <= 0

      @profile, @definition, @from, @to = profile, definition, from, to
      @expected_interval = expected_interval
    end

    def call
      rows = GameMetricObservation.where(game_source_profile: @profile, game_metric_definition: @definition)
        .where(observed_at: @from..@to).order(:observed_at).pluck(:observed_at, :value)
      values = rows.map(&:last)
      first, last = values.first, values.last
      change = values.size >= 2 ? last - first : nil
      {
        points: rows.map { |time, value| { observed_at: time, value: value } },
        sample_count: values.size,
        average: values.empty? ? nil : values.sum / values.size,
        change: change,
        change_percent: change && !first.zero? ? change / first.abs * 100 : nil,
        gaps: @expected_interval ? rows.each_cons(2).filter_map { |a, b|
          { after: a.first, before: b.first } if b.first - a.first > @expected_interval
        } : nil,
        first_observed_at: rows.first&.first,
        last_observed_at: rows.last&.first
      }
    end
  end
end
