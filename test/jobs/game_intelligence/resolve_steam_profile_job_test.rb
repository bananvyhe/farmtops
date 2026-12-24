require "test_helper"
require "minitest/mock"
require "securerandom"

class GameIntelligenceResolveSteamProfileJobTest < ActiveSupport::TestCase
  test "queues collection for an already linked game without looking it up again" do
    key = SecureRandom.hex(8)
    game = Game.create!(name: "Backfill #{key}", slug: key)
    source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam" }
    source.update!(config: { "enabled" => true })
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    news_source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = news_source.news_sections.create!(name: "Main", url: "https://example.com/news")
    article = section.news_articles.create!(news_source: news_source, canonical_url: "https://example.com/#{key}",
      content_hash: key, fetched_at: Time.current)
    article.create_news_article_game!(game: game, request_id: key, identified_game_name: game.name)
    queued = []
    GameIntelligence::CollectSelectedSteamJob.stub(:perform_async, ->(*args) { queued << args }) do
      GameIntelligence::ResolveSteamProfileJob.new.perform(game.id)
    end
    assert_equal [[article.id, profile.id]], queued
  end
end
