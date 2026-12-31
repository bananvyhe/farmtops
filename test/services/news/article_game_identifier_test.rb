require "test_helper"

class News::ArticleGameIdentifierTest < ActiveSupport::TestCase
  class FakeClient
    def initialize(result)
      @result = result
      @captured = []
    end

    attr_reader :captured

    def identify_game(**kwargs)
      @captured << kwargs
      @result
    end
  end

  setup do
    @source = NewsSource.create!(
      name: "Example",
      base_url: "https://example.com",
      active: true,
      crawl_delay_min_seconds: 0,
      crawl_delay_max_seconds: 0
    )
    @section = @source.news_sections.create!(
      name: "Main",
      url: "https://example.com/news",
      active: true
    )
  end

  def build_article(body_text = "The article discusses Elden Ring.")
    @section.news_articles.create!(
      news_source: @source,
      news_section: @section,
      source_article_id: "article-1",
      canonical_url: "https://example.com/news/1",
      title: "Hello",
      preview_text: "Preview",
      body_text: body_text,
      body_html: "<p>Body</p>",
      fetched_at: Time.current,
      content_hash: "hash-1",
      raw_payload: {},
      full_article_available: true,
      source_title: "Hello",
      source_preview_text: "Preview",
      source_body_text: body_text,
      translation_status: :translated,
      translation_target_locale: "ru",
      translation_source_locale: "en"
    )
  end

  test "persists a detected game and links it to the article" do
    article = build_article
    existing_game = Game.create!(
      name: "Elden Ring",
      slug: "elden-ring",
      normalized_name: "elden ring"
    )

    result = News::GameIdentification::Result.new(
      request_id: "req-1",
      article_id: article.id,
      status: "ok",
      identified_game_name: "Elden Ring",
      confidence: 1.0,
      model: "model-path",
      external_game_id: "game-1",
      slug: "elden-ring-remastered",
      error: nil
    )

    client = FakeClient.new(result)
    News::ArticleGameIdentifier.new(article: article, client: client).call(request_id: "req-1")

    article_game = article.reload.news_article_game
    assert_equal "Elden Ring", article_game.identified_game_name
    assert_equal "req-1", article_game.request_id
    assert_equal "elden-ring-remastered", article_game.slug
    assert_equal 1.0, article_game.confidence.to_f
    assert_equal "model-path", article_game.model
    assert_equal "game-1", article_game.external_game_id
    assert_equal existing_game.id, article_game.game.id
    assert_equal "Elden Ring", article_game.game.name
    assert_equal "elden-ring", article_game.game.slug
    assert_equal 1, Game.where(normalized_name: "elden ring").count
    assert_equal "Hello", client.captured.first[:title]
    assert_equal "Preview", client.captured.first[:preview_text]
    assert_equal article.body_text, client.captured.first[:body_text]
  end

  test "stores unknown results without creating a game relation" do
    article = build_article("No game mentioned here.")
    result = News::GameIdentification::Result.new(
      request_id: "req-2",
      article_id: article.id,
      status: "ok",
      identified_game_name: "unknown",
      confidence: 0.0,
      model: "model-path",
      external_game_id: nil,
      slug: nil,
      error: nil
    )

    client = FakeClient.new(result)
    News::ArticleGameIdentifier.new(article: article, client: client).call(request_id: "req-2")

    article_game = article.reload.news_article_game
    assert_equal "unknown", article_game.identified_game_name
    assert_nil article_game.game
    assert_equal "Hello", client.captured.first[:title]
    assert_equal "Preview", client.captured.first[:preview_text]
  end

  test "uses an explicit game title when the recognizer returns unknown" do
    article = build_article
    article.update!(source_title: "Crushed Nuts is a four-person ‘robot party brawler’ where players shove objects")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "unknown", confidence: 0.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call

    relation = article.reload.news_article_game
    assert_equal "Crushed Nuts", relation.game.name
    assert_equal "title_pattern", relation.model
    assert_equal "unknown", relation.raw_response["identified_game_name"]
  end

  test "explicit title prevents linking to a different game from the same studio" do
    article = build_article
    article.update!(source_title: "Vampire Party is a chaotic multiplayer arena brawler from Poncle")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "Vampire Survivors", confidence: 1.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call

    assert_equal "Vampire Party", article.reload.news_article_game.game.name
    assert_equal "title_pattern", article.news_article_game.model
  end

  test "uses the parent instead of the expansion returned by the recognizer" do
    parent = Game.create!(name: "World of Warcraft", slug: "world-of-warcraft")
    article = build_article
    article.update!(source_title: "Forever is an expansion for World of Warcraft")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "Forever", confidence: 1.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call
    assert_equal parent, article.reload.news_article_game.game
  end

  test "does not link the expansion alone when the parent is unknown" do
    article = build_article
    article.update!(source_title: "Forever is an expansion for an unnamed MMO")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "Forever", confidence: 1.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call
    assert_nil article.reload.news_article_game.game
    assert_equal "unknown", article.news_article_game.identified_game_name
  end

  test "corrects a recognizer that returns the original instead of the sequel" do
    Game.create!(name: "Aion", slug: "aion")
    article = build_article
    article.update!(source_title: "Обзор MMO за 2026 год: Aion 2, RuneScape 4 (октябрь 2026)")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "Aion", confidence: 1.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call

    assert_equal "Aion 2", article.reload.news_article_game.game.name
  end

  test "does not link company names returned by the recognizer" do
    NewsSource.create!(name: "MassivelyOP", base_url: "https://massivelyop.com")
    article = build_article
    article.update!(source_title: "Massively")
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: "Massively", confidence: 1.0)
    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call

    assert_nil article.reload.news_article_game.game
    assert_equal "unknown", article.news_article_game.identified_game_name
  end

  test "stores an uncertain result without linking the article to a game" do
    article = build_article
    result = News::GameIdentification::Result.new(
      request_id: "req-3",
      article_id: article.id,
      status: "ok",
      identified_game_name: "Elden Ring",
      confidence: 0.79,
      model: "model-path",
      external_game_id: "game-1",
      slug: "elden-ring",
      error: nil
    )

    News::ArticleGameIdentifier.new(article: article, client: FakeClient.new(result)).call(request_id: "req-3")

    article_game = article.reload.news_article_game
    assert_nil article_game.game
    assert_equal "Elden Ring", article_game.identified_game_name
  end

  test "sends feed-only article text when source body is unavailable" do
    article = build_article
    article.update!(full_article_available: false, source_body_text: nil, body_text: "Feed preview mentions Elden Ring.")
    result = News::GameIdentification::Result.new(
      request_id: "req-4",
      article_id: article.id,
      status: "ok",
      identified_game_name: "unknown",
      confidence: 0.0,
      model: "model-path",
      error: nil
    )
    client = FakeClient.new(result)

    News::ArticleGameIdentifier.new(article: article, client: client).call(request_id: "req-4")

    assert_equal article.body_text, client.captured.first[:body_text]
  end
end
