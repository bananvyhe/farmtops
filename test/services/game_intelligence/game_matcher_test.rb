require "test_helper"
require "securerandom"

class GameIntelligenceGameMatcherTest < ActiveSupport::TestCase
  setup do
    @source = NewsSource.create!(name: SecureRandom.hex(8), base_url: "https://example.com")
    @section = @source.news_sections.create!(name: "Main", url: "https://example.com/news")
  end

  def article(title)
    @section.news_articles.create!(news_source: @source, title: title, source_title: title,
      canonical_url: "https://example.com/#{SecureRandom.hex(8)}", content_hash: SecureRandom.hex(8),
      fetched_at: Time.current, translation_status: :translated)
  end

  def game(name)
    Game.create!(name: name, slug: SecureRandom.hex(8))
  end

  test "matches aliases and leaves repeated calls unchanged" do
    target = game("Example Adventure")
    target.game_aliases.create!(name: "EA 2")
    news = article("EA 2")
    2.times { GameIntelligence::GameMatcher.new(article: news).call }
    assert_equal target, news.reload.news_article_game.game
  end

  test "ambiguous aliases require review and can be resolved" do
    first = game("First")
    second = game("Second")
    [first, second].each { |item| item.game_aliases.create!(name: "Shared Name") }
    news = article("Shared Name")
    GameIntelligence::GameMatcher.new(article: news).call
    review = news.reload.game_match_review
    assert_equal 2, review.candidates.size
    assert_nil review.recognition_requested_at
    assert_nil news.news_article_game
    review.resolve!(second)
    assert_equal second, news.reload.news_article_game.game
    assert review.reload.resolved?
  end

  test "competing mentions in the body skip external recognition" do
    game("First Adventure")
    game("Second Adventure")
    news = article("Weekly roundup")
    news.update!(source_body_text: "First Adventure and Second Adventure appeared this week.")
    GameIntelligence::GameMatcher.new(article: news).call
    review = news.reload.game_match_review
    assert review.ambiguous?
    assert_nil review.recognition_requested_at
    assert_not review.request_recognition!
  end

  test "generic words do not block recognition and longer titles win over prefixes" do
    game("Arena")
    game("Multiplayer")
    target = game("Destiny Rising")
    game("Destiny")
    news = article("Destiny Rising is a multiplayer arena game")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_equal target, news.reload.news_article_game.game
  end

  test "recognizes a numbered sequel even when only the original is in the catalog" do
    original = game("Aion")
    game("RuneScape")
    news = article("Обзор MMO за 2026 год: Aion 2, RuneScape 4 (октябрь 2026)")
    GameIntelligence::GameMatcher.new(article: news).call
    matched = news.reload.news_article_game.game
    assert_equal "Aion 2", matched.name
    assert_not_equal original, matched
  end

  test "leaves corporate news for review instead of linking a company as a game" do
    NewsSource.create!(name: "MassivelyOP", base_url: "https://massivelyop.com")
    game("Massively")
    news = article("Massively studio announces layoffs")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_nil news.reload.news_article_game
    assert news.game_match_review.pending?
  end

  test "ignores a publication alias even without corporate keywords" do
    NewsSource.create!(name: "MassivelyOP", base_url: "https://massivelyop.com")
    game("Massively")
    news = article("Massively")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_nil news.reload.news_article_game
    assert news.game_match_review.pending?
  end

  test "ignores publishers from stored Steam metadata" do
    target = game("Example Adventure")
    source = GameDataSource.create!(key: "steam", name: "Steam")
    target.game_source_profiles.create!(game_data_source: source, external_id: "123",
      metadata: { "store_details" => { "publishers" => ["Example Publisher"] } })
    game("Example Publisher")
    news = article("Example Publisher")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_nil news.reload.news_article_game
  end

  test "reuses an existing numbered game" do
    game("Aion")
    sequel = game("Aion 2")
    news = article("Aion 2 receives an update")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_equal sequel, news.reload.news_article_game.game
  end

  test "links the parent game for an explicitly named expansion" do
    parent = game("World of Warcraft")
    game("Forever")
    news = article("Forever is an expansion for World of Warcraft")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_equal parent, news.reload.news_article_game.game
  end

  test "queues recognition when an expansion has no known parent" do
    game("Forever")
    news = article("Forever is an expansion for an unnamed MMO")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_nil news.reload.news_article_game
    assert news.game_match_review.recognition_requested_at
  end

  test "links a catalog parent when the title starts with it" do
    parent = game("World of Warcraft")
    game("Forever")
    news = article("World of Warcraft: Forever expansion announced")
    GameIntelligence::GameMatcher.new(article: news).call
    assert_equal parent, news.reload.news_article_game.game
  end
end
