require "json"
require "uri"

module GameIntelligence
  class SteamGameLookup
    def initialize(game:, http: News::HttpClient.new)
      @game, @http = game, http
    end

    def call
      source = GameDataSource.find_or_create_by!(key: "steam") do |record|
        record.name = "Steam"
        record.config = { "enabled" => true }
      end
      return unless source.config["enabled"] == true

      existing = GameSourceProfile.find_by(game: game, game_data_source: source)
      return existing if existing

      names = [game.name, *game.game_aliases.pluck(:name)].uniq
      normalized = names.map { |name| GameAlias.normalize(name) }
      results = names.flat_map { |name| search(name) }.uniq { |item| item["id"] }
      exact = results.select { |item| normalized.include?(GameAlias.normalize(item["name"])) }
      matches = exact.select { |item| game_app?(item.fetch("id")) }
      status = matches.one? ? :matched : (matches.empty? ? :not_found : :ambiguous)

      game.with_lock do
        profile = nil
        if matches.one?
          profile = GameSourceProfile.find_or_create_by!(game: game, game_data_source: source) do |record|
            record.external_id = matches.first.fetch("id").to_s
          end
        end
        lookup = GameSteamLookup.find_or_initialize_by(game: game)
        lookup.update!(status: status, searched_at: Time.current, error: nil,
          candidates: results.first(20).map { |item| item.slice("id", "name") })
        profile
      end
    rescue StandardError => e
      GameSteamLookup.find_or_initialize_by(game: game).update!(
        status: :failed, searched_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)
      )
      raise
    end

    private

    attr_reader :game, :http

    def search(name)
      query = URI.encode_www_form(term: name, l: "english", cc: "US")
      data = JSON.parse(http.fetch("https://store.steampowered.com/api/storesearch/?#{query}"))
      raise Collectors::Error, "Invalid Steam search response" unless data["items"].is_a?(Array)

      data["items"].first(20).select { |item| item["id"].is_a?(Integer) && item["id"].positive? && item["name"].present? }
    end

    def game_app?(id)
      data = JSON.parse(http.fetch("https://store.steampowered.com/api/appdetails?appids=#{id}&l=english"))
      entry = data[id.to_s]
      raise Collectors::Error, "Steam app details unavailable for #{id}" unless entry.is_a?(Hash) && entry["success"] == true

      entry.dig("data", "type") == "game"
    end
  end
end
