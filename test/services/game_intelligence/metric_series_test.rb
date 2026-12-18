require "test_helper"
require "securerandom"

class GameIntelligenceMetricSeriesTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    game = Game.create!(name: key, slug: key)
    source = GameDataSource.create!(key: key, name: key)
    @profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    @definition = GameMetricDefinition.create!(key: key, name: key, unit: "count")
    @now = Time.current.change(usec: 0)
  end

  def observe(value, time)
    GameMetricObservation.create!(game_source_profile: @profile, game_metric_definition: @definition,
      value: value, observed_at: time)
  end

  def series
    GameIntelligence::MetricSeries.new(profile: @profile, definition: @definition, from: @now - 3.days, to: @now).call
  end

  test "missing data is not zero filled" do
    assert_nil series[:average]
    observe(0, @now - 2.days)
    assert_nil series[:change]
    observe(10, @now)
    assert_equal 5, series[:average]
    assert_equal 10, series[:change]
    assert_nil series[:change_percent]
    assert_equal 2, series[:points].size
  end

  test "percentage uses first and last observed values" do
    observe(20, @now - 2.days)
    observe(30, @now)
    assert_equal 50, series[:change_percent]
  end
end
