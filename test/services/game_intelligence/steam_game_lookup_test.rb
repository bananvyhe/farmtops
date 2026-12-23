require "test_helper"
require "securerandom"

class GameIntelligenceSteamGameLookupTest < ActiveSupport::TestCase
  class Http
    attr_reader :urls

    def initialize(items, types = {})
      @items, @types, @urls = items, types, []
    end

    def fetch(url)
      @urls << url
      return { items: @items }.to_json if url.include?("/storesearch/")

      id = URI.decode_www_form(URI.parse(url).query).to_h.fetch("appids")
      { id => { success: true, data: { type: @types.fetch(id, "game") } } }.to_json
    end
  end

  setup do
    @game = Game.create!(name: "Example Adventure", slug: SecureRandom.hex(8))
  end

  test "creates a Steam profile for a unique exact game and reuses it" do
    http = Http.new([{ id: 123, name: "Example Adventure" }])
    lookup = GameIntelligence::SteamGameLookup.new(game: @game, http: http)
    profile = lookup.call
    assert_equal "123", profile.external_id
    assert @game.reload.game_steam_lookup.matched?
    requests = http.urls.size
    assert_equal profile, lookup.call
    assert_equal requests, http.urls.size
  end

  test "ambiguous games and DLC do not create a profile" do
    http = Http.new([{ id: 1, name: @game.name }, { id: 2, name: @game.name }, { id: 3, name: @game.name }],
      "3" => "dlc")
    assert_nil GameIntelligence::SteamGameLookup.new(game: @game, http: http).call
    assert @game.reload.game_steam_lookup.ambiguous?
    assert_empty @game.game_source_profiles
  end

  test "aliases can resolve a localized name" do
    @game.game_aliases.create!(name: "English Title")
    http = Http.new([{ id: 123, name: "English Title" }])
    assert_equal "123", GameIntelligence::SteamGameLookup.new(game: @game, http: http).call.external_id
  end

  test "disabled Steam source is respected" do
    GameDataSource.create!(key: "steam", name: "Steam", config: { "enabled" => false })
    http = Http.new([])
    assert_nil GameIntelligence::SteamGameLookup.new(game: @game, http: http).call
    assert_empty http.urls
  end

  test "missing Steam apps are cached and do not trigger retries" do
    http = Http.new([{ id: 123, name: @game.name }])
    original_fetch = http.method(:fetch)
    http.define_singleton_method(:fetch) do |url|
      raise News::HttpClient::Error.new("HTTP 404", status: 404) if url.include?("/appdetails")

      original_fetch.call(url)
    end
    lookup = GameIntelligence::SteamGameLookup.new(game: @game, http: http)
    assert_nil lookup.call
    assert @game.reload.game_steam_lookup.not_found?
    requests = http.urls.size
    assert_nil lookup.call
    assert_equal requests, http.urls.size
  end

  test "temporary Steam errors remain retryable" do
    http = Object.new
    http.define_singleton_method(:fetch) { |_url| raise News::HttpClient::Error.new("HTTP 503", status: 503) }
    lookup = GameIntelligence::SteamGameLookup.new(game: @game, http: http)
    assert_raises(GameIntelligence::Collectors::Error) { lookup.call }
    assert @game.reload.game_steam_lookup.failed?
  end

  test "duplicate game names do not receive an automatic Steam profile" do
    other = Game.create!(name: @game.name, slug: SecureRandom.hex(8))
    http = Http.new([{ id: 123, name: @game.name }])
    assert_nil GameIntelligence::SteamGameLookup.new(game: @game, http: http).call
    assert @game.reload.game_steam_lookup.ambiguous?
    assert_empty @game.game_source_profiles
    assert_empty other.game_source_profiles
  end
end
