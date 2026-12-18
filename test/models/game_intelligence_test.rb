require "test_helper"
require "securerandom"

class GameIntelligenceTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    @game = Game.create!(name: "Game #{key}", slug: key)
    @source = GameDataSource.create!(key: key, name: "Test source")
    @profile = GameSourceProfile.create!(game: @game, game_data_source: @source, external_id: key)
    @metric = GameMetricDefinition.create!(key: key, name: "Followers", unit: "count")
    @time = Time.current.change(usec: 0)
  end

  test "observations are unique per profile, metric and time" do
    attributes = { game_source_profile: @profile, game_metric_definition: @metric, observed_at: @time, value: 12 }
    observation = GameMetricObservation.create!(attributes)
    assert_equal 12, observation.value
    assert_not GameMetricObservation.new(attributes).valid?
    assert GameMetricObservation.new(attributes.merge(observed_at: @time + 1.hour)).valid?
  end

  test "source identities are unique" do
    assert_not GameSourceProfile.new(game: @game, game_data_source: @source, external_id: "other").valid?
    other_game = Game.create!(name: "Other", slug: SecureRandom.hex(8))
    assert_not GameSourceProfile.new(game: other_game, game_data_source: @source, external_id: @profile.external_id).valid?
  end

  test "events cannot use another game's profile" do
    other_game = Game.create!(name: "Other", slug: SecureRandom.hex(8))
    event = GameEvent.new(game: other_game, game_source_profile: @profile, kind: "release", occurred_at: @time)
    assert_not event.valid?
    event.game = @game
    assert event.valid?
  end

  test "snapshots retain their captured metrics and are unique per game and time" do
    snapshot = GameSnapshot.create!(game: @game, captured_at: @time, metrics: { "followers" => 12 })
    assert_equal 12, snapshot.reload.metrics.fetch("followers")
    assert_not GameSnapshot.new(game: @game, captured_at: @time).valid?
  end
end
