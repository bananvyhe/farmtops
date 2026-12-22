require "test_helper"
require "minitest/mock"

class GameIntelligenceSteamReviewExcerptsTest < ActiveSupport::TestCase
  class Http
    def fetch(url)
      input = JSON.parse(URI.decode_www_form(URI.parse(url).query).to_h.fetch("input_json"))
      positive = input.fetch("review_type") == 1
      { response: { reviews: [{ recommendationid: positive ? "1" : "2", voted_up: positive,
        timestamp_created: 1_700_000_000, review: "[b]Example[/b] review", language: "english",
        author: { steamid: "123" } }] } }.to_json
    end
  end

  test "collects recent positive and negative excerpts with attribution" do
    profile = Struct.new(:external_id).new("570")
    result = GameIntelligence::Collectors::SteamReviewExcerpts.new(http: Http.new).call(profile)
    assert_equal [true, false], result.reviews.map { |review| review[:positive] }
    assert_equal "Example review", result.reviews.first[:excerpt]
    assert_equal "https://steamcommunity.com/profiles/123/recommended/570/", result.reviews.first[:source_url]
  end

  test "empty review results are valid for unreleased games" do
    http = Object.new
    http.define_singleton_method(:fetch) { |_url| { response: { total_matching: 0 } }.to_json }
    result = GameIntelligence::Collectors::SteamReviewExcerpts.new(http: http).call(Struct.new(:external_id).new("123"))
    assert_empty result.reviews
  end

  test "persists excerpts idempotently" do
    game = Game.create!(name: "Review test", slug: SecureRandom.hex(8))
    source = GameDataSource.find_or_create_by!(key: "steam") { |s| s.name = "Steam" }
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: SecureRandom.hex(8))
    result = GameIntelligence::Collectors::SteamReviewExcerpts.new(http: Http.new).call(Struct.new(:external_id).new("570"))
    2.times { GameIntelligence::PersistResult.new(profile: profile, result: result, observed_at: Time.current).call }
    assert_equal 2, profile.game_review_excerpts.count
    assert_equal 2, GameIntelligence::LatestSteamReviews.new(game: game).call.size
  end
end
