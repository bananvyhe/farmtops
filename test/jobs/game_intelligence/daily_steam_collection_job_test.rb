require "test_helper"
require "minitest/mock"
require "securerandom"

class GameIntelligenceDailySteamCollectionJobTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    game = Game.create!(name: "Daily #{key}", slug: key)
    source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam" }
    source.update!(config: { "enabled" => true })
    @profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    @date = Time.current.utc.to_date.iso8601
  end

  test "collects once per day without a linked article" do
    calls = 0
    collector = Object.new
    collector.define_singleton_method(:call) do |_profile|
      calls += 1
      GameIntelligence::Collectors::Result.new(metrics: { "steam.current_players" => [12, "count"] })
    end
    GameIntelligence::Collectors.stub(:build, ->(_key) { collector }) do
      2.times { GameIntelligence::DailySteamCollectionJob.new.perform(@profile.id, @date, "steam_current_players") }
    end
    assert_equal 1, calls
    assert_equal 1, @profile.game_daily_collection_runs.succeeded.count
    assert_equal 1, @profile.game_metric_observations.count
  end

  test "does not backdate a delayed job" do
    GameIntelligence::Collectors.stub(:build, ->(*) { flunk "unexpected collection" }) do
      GameIntelligence::DailySteamCollectionJob.new.perform(@profile.id, "2000-01-01", "steam_current_players")
    end
    assert_empty @profile.game_daily_collection_runs
  end
end
