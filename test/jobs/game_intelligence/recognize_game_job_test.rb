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

  test "service failures wait for a queue kick" do
    client = Object.new
    calls = 0
    client.define_singleton_method(:identify_game) { |**_| calls += 1; raise News::GameIdentification::Error, "unavailable" }
    constructor = News::ArticleGameIdentifier.method(:new)
    News::ArticleGameIdentifier.stub(:new, ->(article:) { constructor.call(article: article, client: client) }) do
      2.times { GameIntelligence::RecognizeGameJob.new.perform(@review.id) }
    end
    assert_equal 1, calls
    assert_nil @review.reload.recognition_started_at
    assert_match "unavailable", @review.recognition_error
    assert @review.pending?
  end

  test "recovery queues failed recognition once and clears the error" do
    @review.update!(recognition_error: "News::GameIdentification::Error: unavailable")
    queued = []
    GameIntelligence::RecognizeGameJob.stub(:perform_async, ->(id) { queued << id }) do
      assert_equal({ enqueued: 1 }, GameIntelligence::RecognitionRecovery.new.call)
      assert_equal({ enqueued: 0 }, GameIntelligence::RecognitionRecovery.new.call)
    end
    assert_equal [@review.id], queued
    assert_nil @review.reload.recognition_error
  end

  test "queue kick retries a completed unknown result" do
    @review.update!(recognition_finished_at: Time.current)
    queued = []
    GameIntelligence::RecognizeGameJob.stub(:perform_async, ->(id) { queued << id }) do
      assert_equal({ enqueued: 1 }, GameIntelligence::RecognitionRecovery.new.call)
    end
    assert_equal [@review.id], queued
    assert_nil @review.reload.recognition_finished_at
  end
end
