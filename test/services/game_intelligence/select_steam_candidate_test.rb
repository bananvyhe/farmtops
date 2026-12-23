require "test_helper"
require "minitest/mock"
require "securerandom"

class GameIntelligenceSelectSteamCandidateTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    @game = Game.create!(name: "Example", slug: key)
    @source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam"; s.config = { "enabled" => true } }
    @lookup = GameSteamLookup.create!(game: @game, status: :ambiguous, searched_at: Time.current,
      candidates: [{ "id" => 123, "name" => "Example" }])
    news_source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = news_source.news_sections.create!(name: "Main", url: "https://example.com/news")
    @article = section.news_articles.create!(news_source: news_source, canonical_url: "https://example.com/#{key}",
      content_hash: key, fetched_at: Time.current)
    @article.create_news_article_game!(game: @game, request_id: key, identified_game_name: @game.name)
    @http = Object.new
    @http.define_singleton_method(:fetch) { |_url| { "123" => { success: true, data: { type: "game", name: "Example" } } }.to_json }
  end

  test "selection confirms the candidate and queues the linked article" do
    queued = []
    GameIntelligence::CollectSelectedSteamJob.stub(:perform_async, ->(*args) { queued << args }) do
      result = GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, article_id: @article.id, http: @http).call
      assert result[:queued]
      assert_equal "123", GameSourceProfile.find(result[:profile_id]).external_id
      assert_equal [[@article.id, result[:profile_id]]], queued
    end
    assert @lookup.reload.matched?
  end

  test "rejects unknown candidates and unrelated articles" do
    assert_raises(GameIntelligence::SelectSteamCandidate::Error) do
      GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 999, http: @http).call
    end
    assert_raises(GameIntelligence::SelectSteamCandidate::Error) do
      GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, article_id: -1, http: @http).call
    end
    assert_empty @game.game_source_profiles
  end

  test "does not overwrite a different existing profile" do
    profile = GameSourceProfile.create!(game: @game, game_data_source: @source, external_id: "456")
    assert_raises(GameIntelligence::SelectSteamCandidate::Error) do
      GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, article_id: @article.id, http: @http).call
    end
    assert_equal "456", profile.reload.external_id
  end

  test "reuses an existing matching profile without depending on Steam availability" do
    profile = GameSourceProfile.create!(game: @game, game_data_source: @source, external_id: "123")
    http = Object.new
    http.define_singleton_method(:fetch) { |_| raise "unexpected Steam request" }
    GameIntelligence::CollectSelectedSteamJob.stub(:perform_async, ->(*_) { true }) do
      result = GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, article_id: @article.id, http: http).call
      assert_equal profile.id, result[:profile_id]
      assert result[:queued]
    end
    assert @lookup.reload.matched?
  end

  test "temporary Steam failures are reported separately for new profiles" do
    http = Object.new
    http.define_singleton_method(:fetch) { |_| { "123" => { success: false } }.to_json }
    assert_raises(GameIntelligence::SelectSteamCandidate::Unavailable) do
      GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, http: http).call
    end
    assert_empty @game.game_source_profiles
  end

  test "verifies candidates in the same Steam region used by search" do
    urls = []
    http = Object.new
    http.define_singleton_method(:fetch) do |url|
      urls << url
      { "123" => { success: true, data: { type: "game", name: "Example" } } }.to_json
    end
    GameIntelligence::CollectSelectedSteamJob.stub(:perform_async, ->(*_) { true }) do
      GameIntelligence::SelectSteamCandidate.new(game: @game, app_id: 123, article_id: @article.id, http: http).call
    end
    assert_match "cc=US", urls.first
  end
end
