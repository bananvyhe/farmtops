require "test_helper"
require "securerandom"

class GameIntelligenceCaptureNewsSnapshotTest < ActiveSupport::TestCase
  setup do
    key = SecureRandom.hex(8)
    @game = Game.create!(name: key, slug: key)
    @source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = @source.news_sections.create!(name: "Main", url: "https://example.com/news")
    @time = Time.current.change(usec: 0)
    @article = section.news_articles.create!(news_source: @source, canonical_url: "https://example.com/#{key}",
      content_hash: key, fetched_at: @time, published_at: @time - 1.hour)
    source = GameDataSource.create!(key: key, name: key)
    @profile = GameSourceProfile.create!(game: @game, game_data_source: source, external_id: key)
    @metric = GameMetricDefinition.create!(key: key, name: key, unit: "count")
  end

  test "captures only observations available at publication and is repeatable" do
    [[5, 2.hours.ago], [99, @time]].each do |value, time|
      GameMetricObservation.create!(game_source_profile: @profile, game_metric_definition: @metric,
        value: value, observed_at: time)
    end
    2.times { GameIntelligence::CaptureNewsSnapshot.new(article: @article, game: @game).call }
    snapshot = @article.reload.news_game_snapshot.game_snapshot
    assert_equal 1, @game.game_snapshots.count
    assert_equal "5.0", snapshot.metrics.values.first.fetch("value")
  end

  test "no historical measurements produces an empty snapshot" do
    link = GameIntelligence::CaptureNewsSnapshot.new(article: @article, game: @game).call
    assert_empty link.game_snapshot.metrics
  end

  test "explicit collection fills an empty snapshot with its actual collection time" do
    capture = GameIntelligence::CaptureNewsSnapshot.new(article: @article, game: @game)
    capture.call
    GameMetricObservation.create!(game_source_profile: @profile, game_metric_definition: @metric,
      value: 7, observed_at: Time.current)
    2.times { capture.capture_collection! }
    snapshot = @article.reload.news_game_snapshot.game_snapshot
    assert_equal "collection_time", snapshot.metadata["basis"]
    assert_operator snapshot.captured_at, :>, @article.published_at
    assert_equal "7.0", snapshot.metrics.values.first["value"]
  end
end
