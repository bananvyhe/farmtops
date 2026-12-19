require "test_helper"
require "minitest/mock"
require "securerandom"

class GameIntelligenceRecognizeGameJobTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = source.news_sections.create!(name: "Main", url: "https://example.com/news")
    @article = section.news_articles.create!(news_source: source, canonical_url: "https://example.com/#{key}",
      content_hash: key, title: "Unknown title", fetched_at: Time.current)
    GameIntelligence::GameMatcher.new(article: @article).call
    @review = @article.reload.game_match_review
  end

  test "missing local match queues recognition and links the result once" do
    assert @review.recognition_requested_at
    game_name = "Recognized #{SecureRandom.hex(4)}"
    result = News::GameIdentification::Result.new(status: "ok", identified_game_name: game_name,
      slug: game_name.parameterize, confidence: 1.0, model: "test")
    client = Object.new
    calls = 0
    client.define_singleton_method(:identify_game) { |**_| calls += 1; result }
    constructor = News::ArticleGameIdentifier.method(:new)
    News::ArticleGameIdentifier.stub(:new, ->(article:) { constructor.call(article: article, client: client) }) do
      2.times { GameIntelligence::RecognizeGameJob.new.perform(@review.id) }
    end
    assert_equal 1, calls
    assert @review.reload.resolved?
    assert_equal game_name, @article.reload.news_article_game.game.name
  end

  test "recognition failures remain retryable" do
    client = Object.new
    client.define_singleton_method(:identify_game) { |**_| raise News::GameIdentification::Error, "unavailable" }
    constructor = News::ArticleGameIdentifier.method(:new)
    News::ArticleGameIdentifier.stub(:new, ->(article:) { constructor.call(article: article, client: client) }) do
      assert_raises(News::GameIdentification::Error) { GameIntelligence::RecognizeGameJob.new.perform(@review.id) }
    end
    assert_nil @review.reload.recognition_started_at
    assert_match "unavailable", @review.recognition_error
    assert @review.pending?
  end
end
