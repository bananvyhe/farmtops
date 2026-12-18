require "test_helper"
require "securerandom"

class GameIntelligenceLatestSteamStatsTest < ActiveSupport::TestCase
  test "returns latest real observations without filling missing values" do
    key = SecureRandom.hex(8)
    game = Game.create!(name: key, slug: key)
    assert_nil GameIntelligence::LatestSteamStats.new(game: game).call

    source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam" }
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    metric = GameMetricDefinition.find_or_create_by!(key: "steam.current_players") do |m|
      m.name = "Players"
      m.unit = "count"
    end
    [10, 20].each_with_index do |value, index|
      GameMetricObservation.create!(game_source_profile: profile, game_metric_definition: metric,
        value: value, observed_at: (2 - index).hours.ago)
    end
    stats = GameIntelligence::LatestSteamStats.new(game: game).call
    assert_equal 20, stats[:players]
    assert_nil stats[:reviews]
  end
end
