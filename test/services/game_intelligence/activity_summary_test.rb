require "test_helper"
require "securerandom"

class GameIntelligenceActivitySummaryTest < ActiveSupport::TestCase
  test "missing collection is unknown and observed updates are counted" do
    key = SecureRandom.hex(8)
    game = Game.create!(name: key, slug: key)
    source = GameDataSource.create!(key: key, name: key)
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: key)
    summary = GameIntelligence::ActivitySummary.new(game: game)
    assert_nil summary.call[:update_mentions_7d]
    news_source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = news_source.news_sections.create!(name: "Main", url: "https://example.com/news")
    article = section.news_articles.create!(news_source: news_source, canonical_url: "https://example.com/#{key}",
      content_hash: key, fetched_at: Time.current)
    GameCollectionRun.create!(news_article: article, game_source_profile: profile, collector: "rss",
      status: :succeeded, finished_at: 1.minute.ago)
    game.game_events.create!(game_source_profile: profile, kind: "rss_entry", external_id: key,
      occurred_at: 1.day.ago, metadata: { "title" => "Version update" })
    assert_equal 1, summary.call[:update_mentions_7d]
    assert_nil summary.call[:change]
  end
end
