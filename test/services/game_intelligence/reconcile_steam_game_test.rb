require "test_helper"

class GameIntelligenceReconcileSteamGameTest < ActiveSupport::TestCase
  setup do
    @owner = Game.create!(name: "BitCraft", slug: "bitcraft")
    @duplicate = Game.create!(name: "BitCraft Online", slug: "bitcraft-online")
    @steam = GameDataSource.create!(key: "steam", name: "Steam", config: { "enabled" => true })
    @profile = GameSourceProfile.create!(game: @owner, game_data_source: @steam, external_id: "3454650")
    source = NewsSource.create!(name: "Test", base_url: "https://example.com")
    section = source.news_sections.create!(name: "News", url: "https://example.com/news")
    @article = section.news_articles.create!(news_source: source, title: "BitCraft news",
      canonical_url: "https://example.com/1", content_hash: "one", fetched_at: Time.current, translation_status: :translated)
    @article.create_news_article_game!(game: @duplicate, request_id: "test", identified_game_name: @duplicate.name)
  end

  test "keeps the existing AppID owner and moves article links and aliases" do
    @duplicate.game_aliases.create!(name: "BitCraft MMO")
    review = GameMatchReview.create!(news_article: @article, resolved_game: @duplicate, status: :resolved)
    profile = GameIntelligence::ReconcileSteamGame.new(game: @duplicate, profile: @profile, steam_name: "BitCraft Online").call
    assert_equal @profile.id, profile.id
    assert_not Game.exists?(@duplicate.id)
    assert_equal @owner.id, @article.reload.news_article_game.game_id
    assert_equal @owner.id, review.reload.resolved_game_id
    assert_equal "BitCraft Online", @owner.reload.name
    assert_includes @owner.game_aliases.pluck(:name), "BitCraft"
    assert_includes @owner.game_aliases.pluck(:name), "BitCraft MMO"
    assert_equal 1, GameSourceProfile.where(game_data_source: @steam, external_id: "3454650").count
  end

  test "does not merge a duplicate with independent data" do
    @duplicate.news_game_bookmarks.create!(visitor_uuid: SecureRandom.uuid, bookmarked_at: Time.current)
    assert_raises(GameIntelligence::ReconcileSteamGame::Conflict) do
      GameIntelligence::ReconcileSteamGame.new(game: @duplicate, profile: @profile, steam_name: "BitCraft Online").call
    end
    assert_equal @duplicate.id, @article.reload.news_article_game.game_id
    assert_equal "BitCraft", @owner.reload.name
  end

  test "lookup reuses an occupied AppID after Steam confirms the name" do
    http = Object.new
    http.define_singleton_method(:fetch) do |url|
      if url.include?("/storesearch/")
        { items: [{ id: 3454650, name: "BitCraft Online" }] }.to_json
      else
        { "3454650" => { success: true, data: { type: "game", name: "BitCraft Online" } } }.to_json
      end
    end
    result = GameIntelligence::SteamGameLookup.new(game: @duplicate, http: http).call
    assert_equal @profile.id, result.id
    assert_not Game.exists?(@duplicate.id)
    assert_equal @owner.id, @article.reload.news_article_game.game_id
  end
end
