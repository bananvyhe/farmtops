require "test_helper"

class GameIntelligenceCollectorsTest < ActiveSupport::TestCase
  FakeHttp = Struct.new(:body) do
    def fetch(_url)
      body
    end
  end

  test "players and reviews retain actual zero values" do
    profile = Struct.new(:external_id).new("123")
    players = GameIntelligence::Collectors::SteamCurrentPlayers.new(http: FakeHttp.new('{"response":{"result":1,"player_count":0}}'))
    assert_equal [0, "count"], players.call(profile).metrics["steam.current_players"]
    reviews = GameIntelligence::Collectors::SteamReviews.new(http: FakeHttp.new('{"response":{"query_summary":{"total_reviews":2,"total_positive":1,"total_negative":1}}}'))
    assert_equal [2, "count"], reviews.call(profile).metrics["steam.reviews_total"]
  end

  test "missing data fails without inventing a count" do
    profile = Struct.new(:external_id).new("123")
    collector = GameIntelligence::Collectors::SteamCurrentPlayers.new(http: FakeHttp.new('{"response":{"result":1}}'))
    assert_raises(GameIntelligence::Collectors::Error) { collector.call(profile) }
  end

  test "HTTP errors distinguish permanent failures from temporary ones" do
    profile = Struct.new(:external_id).new("123")
    [404, 410, 403, 429, 503].each do |status|
      http = Object.new
      http.define_singleton_method(:fetch) { |_url| raise News::HttpClient::Error.new("HTTP #{status}", status: status) }
      collector = GameIntelligence::Collectors::SteamCurrentPlayers.new(http: http)
      error = assert_raises(GameIntelligence::Collectors::Error) { collector.call(profile) }
      assert_equal [403, 404, 410].include?(status), error.is_a?(GameIntelligence::Collectors::PermanentError)
      assert_equal [404, 410].include?(status), error.is_a?(GameIntelligence::Collectors::Unavailable)
    end
  end

  test "steam news and store details are parsed" do
    profile = Struct.new(:external_id).new("123")
    news = GameIntelligence::Collectors::SteamNews.new(http: FakeHttp.new('{"appnews":{"newsitems":[{"gid":"42","date":1700000000,"title":"Update","url":"https://example.com"}]}}'))
    assert_equal "42", news.call(profile).events.first[:external_id]
    details = GameIntelligence::Collectors::SteamStoreDetails.new(http: FakeHttp.new('{"123":{"success":true,"data":{"name":"Example","is_free":false}}}'))
    assert_equal false, details.call(profile).profile_metadata.dig("store_details", "is_free")
  end

  test "RSS and Atom entries use stable identifiers" do
    profile = Struct.new(:metadata).new({ "feed_url" => "https://example.com/feed" })
    rss = '<rss><channel><item><guid>42</guid><title>Update</title><pubDate>Tue, 14 Nov 2023 22:13:20 GMT</pubDate></item></channel></rss>'
    atom = '<feed xmlns="http://www.w3.org/2005/Atom"><entry><id>43</id><title>Update</title><updated>2023-11-14T22:13:20Z</updated><link href="https://example.com/post"/></entry></feed>'
    assert_equal "42", GameIntelligence::Collectors::Rss.new(http: FakeHttp.new(rss)).call(profile).events.first[:external_id]
    assert_equal "43", GameIntelligence::Collectors::Rss.new(http: FakeHttp.new(atom)).call(profile).events.first[:external_id]
  end

  test "persistence is repeatable" do
    game = Game.create!(name: "Example", slug: SecureRandom.hex(8))
    source = GameDataSource.create!(key: SecureRandom.hex(8), name: "Steam")
    profile = GameSourceProfile.create!(game: game, game_data_source: source, external_id: "123")
    time = Time.current.change(usec: 0)
    result = GameIntelligence::Collectors::Result.new(
      metrics: { "steam.current_players" => [12, "count"] },
      events: [{ external_id: "42", kind: "steam_news", occurred_at: time, metadata: {} }]
    )
    2.times { GameIntelligence::PersistResult.new(profile: profile, result: result, observed_at: time).call }
    assert_equal 1, profile.game_metric_observations.count
    assert_equal 1, profile.game_events.count
  end
end
