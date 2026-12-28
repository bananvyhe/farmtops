require "test_helper"
require "securerandom"

class GameIntelligenceNewsSteamHistoryTest < ActiveSupport::TestCase
  test "returns daily averages for the game and omits metrics with insufficient days" do
    key = SecureRandom.hex(8)
    game = Game.create!(name: key, slug: key)
    source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam" }
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    metric = GameMetricDefinition.find_or_create_by!(key: "steam.current_players") do |m|
      m.name = "Players"
      m.unit = "count"
    end
    now = Time.utc(2026, 12, 28, 12)
    [[10, 2.days.ago(now)], [30, 2.days.ago(now) + 1.hour], [50, 1.day.ago(now)],
      [999, 31.days.ago(now)]].each do |value, time|
      GameMetricObservation.create!(game_source_profile: profile, game_metric_definition: metric,
        value: value, observed_at: time)
    end
    history = GameIntelligence::NewsSteamHistory.new(game: game, now: now).call
    assert_equal [{ date: "2026-12-26", value: 20.0 }, { date: "2026-12-27", value: 50.0 }], history[:players]
    assert_nil history[:reviews]
    assert_empty GameIntelligence::NewsSteamHistory.new(game: nil, now: now).call
  end
end
