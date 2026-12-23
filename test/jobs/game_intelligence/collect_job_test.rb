require "test_helper"
require "minitest/mock"
require "securerandom"

class GameIntelligenceCollectJobTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    @game = Game.create!(name: key, slug: key)
    @source = GameDataSource.create!(key: "steam", name: "Steam", config: { "enabled" => true })
    @profile = GameSourceProfile.create!(game: @game, game_data_source: @source, external_id: "123")
    news_source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = news_source.news_sections.create!(name: "Main", url: "https://example.com/news")
    @article = section.news_articles.create!(news_source: news_source, canonical_url: "https://example.com/#{key}",
      content_hash: key, fetched_at: Time.current)
    @article.create_news_article_game!(game: @game, request_id: key, identified_game_name: key)
  end

  test "repeated jobs collect once" do
    calls = 0
    collector = Object.new
    collector.define_singleton_method(:call) do |_profile|
      calls += 1
      GameIntelligence::Collectors::Result.new(metrics: { "steam.current_players" => [7, "count"] })
    end
    GameIntelligence::Collectors.stub(:build, ->(_key) { collector }) do
      2.times { GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players") }
    end
    assert_equal 1, calls
    assert_equal 1, @profile.game_metric_observations.count
    assert @article.game_collection_runs.first.succeeded?
  end

  test "errors are recorded and a later attempt can succeed" do
    failing = Object.new
    failing.define_singleton_method(:call) { |_profile| raise GameIntelligence::Collectors::Error, "unavailable" }
    GameIntelligence::Collectors.stub(:build, ->(_key) { failing }) do
      assert_raises(GameIntelligence::Collectors::Error) do
        GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players")
      end
    end
    run = @article.game_collection_runs.first
    assert run.failed?
    assert_match "unavailable", run.error
    assert_equal 0, @profile.game_metric_observations.count
    recovered = Object.new
    recovered.define_singleton_method(:call) do |_profile|
      GameIntelligence::Collectors::Result.new(metrics: { "steam.current_players" => [8, "count"] })
    end
    GameIntelligence::Collectors.stub(:build, ->(_key) { recovered }) do
      GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players")
    end
    assert run.reload.succeeded?
    assert_equal 1, @profile.game_metric_observations.count
  end

  test "permanent errors are recorded and duplicate jobs do not collect again" do
    calls = 0
    collector = Object.new
    collector.define_singleton_method(:call) do |_profile|
      calls += 1
      raise GameIntelligence::Collectors::PermanentError, "HTTP 403"
    end
    GameIntelligence::Collectors.stub(:build, ->(_key) { collector }) do
      2.times { GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players") }
    end
    run = @article.game_collection_runs.first
    assert run.failed?
    assert_match "HTTP 403", run.error
    assert_equal 1, calls
  end

  test "unavailable player counts are skipped without recording zero" do
    collector = Object.new
    collector.define_singleton_method(:call) { |_profile| raise GameIntelligence::Collectors::Unavailable, "not available" }
    GameIntelligence::Collectors.stub(:build, ->(_key) { collector }) do
      2.times { GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players") }
    end
    assert @article.game_collection_runs.first.skipped?
    assert_empty @profile.game_metric_observations
  end

  test "legacy player 404 is skipped without another request" do
    run = GameCollectionRun.create!(news_article: @article, game_source_profile: @profile,
      collector: "steam_current_players", status: :failed, error: "GameIntelligence::Collectors::PermanentError: HTTP 404 for Steam")
    GameIntelligence::Collectors.stub(:build, ->(_) { flunk "must not request Steam again" }) do
      GameIntelligence::CollectJob.new.perform(@article.id, @profile.id, "steam_current_players")
    end
    assert run.reload.skipped?
    assert_match "404", run.error
  end

  test "dispatch captures a snapshot before scheduling collectors" do
    GameIntelligence::SteamGameLookup.stub(:new, ->(**_) { Object.new.tap { |lookup| lookup.define_singleton_method(:call) { nil } } }) do
      GameIntelligence::DispatchJob.new.perform(@article.id, @game.id)
    end
    assert @article.reload.news_game_snapshot
  end

  test "dispatch schedules Steam collectors after lookup" do
    lookup = Object.new
    lookup.define_singleton_method(:call) { nil }
    GameIntelligence::SteamGameLookup.stub(:new, ->(**_) { lookup }) do
      GameIntelligence::DispatchJob.new.perform(@article.id, @game.id)
    end
    jobs = GameIntelligence::CollectJob.jobs.select { |job| job["args"].first == @article.id }
    assert_equal 5, jobs.size
    assert_equal GameIntelligence::Collectors.for_source("steam").sort, jobs.map { |job| job["args"].last }.sort
  end
end
