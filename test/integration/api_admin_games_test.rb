require "test_helper"

class ApiAdminGamesTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(email: "game-admin@example.com", password: "Password123!", role: :admin, active: true)
    @game = Game.create!(name: "Wrong Company", slug: "wrong-company")
    @source = NewsSource.create!(name: "Test", base_url: "https://example.com")
    @section = @source.news_sections.create!(name: "News", url: "https://example.com/news")
    @article = @section.news_articles.create!(news_source: @source, title: "News",
      canonical_url: "https://example.com/1", content_hash: "article-1",
      fetched_at: Time.current, translation_status: :translated)
    @article.create_news_article_game!(game: @game, request_id: "test", identified_game_name: @game.name)
  end

  test "admin previews and deletes the game while preserving articles" do
    shard = Shard.create!(game: @game, user: @admin, name: "Test", world_seed: "seed")
    layer = shard.default_layer
    ShardLayerMembership.create!(shard: shard, shard_layer: layer, user: @admin,
      joined_at: Time.current, last_seen_at: Time.current)
    ShardChatMessage.create!(shard: shard, user: @admin, content: "Hello")
    ShardBotChatMessage.create!(shard: shard, user: @admin, content: "Hello", planned_at: Time.current)
    NewsGameBookmark.create!(game: @game, user: @admin, bookmarked_at: Time.current)
    @game.game_aliases.create!(name: "Alias")
    source = GameDataSource.create!(key: "test", name: "Test")
    profile = GameSourceProfile.create!(game: @game, game_data_source: source, external_id: "123")
    GameCollectionRun.create!(news_article: @article, game_source_profile: profile, collector: "test")
    GameEvent.create!(game: @game, game_source_profile: profile, kind: "test", occurred_at: Time.current)
    snapshot = GameSnapshot.create!(game: @game, captured_at: Time.current)
    NewsGameSnapshot.create!(news_article: @article, game_snapshot: snapshot)
    GameMatchReview.create!(news_article: @article, resolved_game: @game, status: :resolved)

    csrf = login_as(@admin)
    get "/api/admin/games", params: { q: "Company" }
    assert_response :success
    assert_equal [@game.id], json_response["games"].map { |game| game["id"] }
    get "/api/admin/games/#{@game.id}"
    assert_response :success
    assert_equal 2, json_response.dig("impact", "messages")
    assert_equal 1, json_response.dig("impact", "articles")
    assert_equal @article.id, json_response["articles"].first["id"]

    delete "/api/admin/games/#{@game.id}", params: { confirmation: "wrong" }, headers: { "X-CSRF-Token" => csrf }, as: :json
    assert_response :unprocessable_entity
    assert Game.exists?(@game.id)

    delete "/api/admin/games/#{@game.id}", params: { confirmation: @game.name }, headers: { "X-CSRF-Token" => csrf }, as: :json
    assert_response :no_content
    assert_not Game.exists?(@game.id)
    assert NewsArticle.exists?(@article.id)
    assert_nil @article.reload.news_article_game
    assert @article.game_match_review.dismissed?
    assert_not ShardBotChatMessage.exists?(shard_id: shard.id)
    assert_not GameCollectionRun.exists?(game_source_profile_id: profile.id)
    assert_not NewsGameSnapshot.exists?(news_article_id: @article.id)
    GameIntelligence::GameMatcher.new(article: @article).call
    assert_nil @article.reload.news_article_game
  end

  test "non admin cannot delete games" do
    user = User.create!(email: "game-client@example.com", password: "Password123!", role: :client, active: true)
    csrf = login_as(user)
    delete "/api/admin/games/#{@game.id}", params: { confirmation: @game.name }, headers: { "X-CSRF-Token" => csrf }, as: :json
    assert_response :forbidden
    assert Game.exists?(@game.id)
  end

  test "catalog filters games without linked articles and includes counts" do
    unlinked = Game.create!(name: "Unlinked", slug: "unlinked")
    login_as(@admin)
    get "/api/admin/games"
    assert_response :success
    assert_equal 2, json_response["total"]
    assert_equal 1, json_response["games"].find { |game| game["id"] == @game.id }["articles"]
    get "/api/admin/games", params: { without_articles: "true" }
    assert_response :success
    assert_equal [unlinked.id], json_response["games"].map { |game| game["id"] }
  end

  test "preview and deletion work without the optional bot messages table" do
    Shard.create!(game: @game, user: @admin, name: "Test", world_seed: "seed")
    csrf = login_as(@admin)
    ShardBotChatMessage.stub(:table_exists?, false) do
      get "/api/admin/games/#{@game.id}"
      assert_response :success
      assert_equal 0, json_response.dig("impact", "messages")
      delete "/api/admin/games/#{@game.id}", params: { confirmation: @game.name },
        headers: { "X-CSRF-Token" => csrf }, as: :json
      assert_response :no_content
    end
    assert_not Game.exists?(@game.id)
  end
end
