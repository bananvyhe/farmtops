require "json"
require "uri"

module GameIntelligence
  class SteamGameLookup
    def initialize(game:, http: News::HttpClient.new, refresh: false)
      @game, @http, @refresh = game, http, refresh
    end

    def call
      source = GameDataSource.find_or_create_by!(key: "steam") do |record|
        record.name = "Steam"
        record.config = { "enabled" => true }
      end
      return unless source.config["enabled"] == true

      existing = GameSourceProfile.find_by(game: game, game_data_source: source)
      if existing
        if @refresh
          details = game_details(existing.external_id)
          ReconcileSteamGame.new(game: game, profile: existing, steam_name: details["name"]).call if details&.dig("name").present?
        end
        return existing
      end
      return if skipped_result?
      return if !@refresh && cached_result?

      names = [game.name, *game.game_aliases.pluck(:name)].uniq
      normalized = names.map { |name| GameAlias.normalize(name) }
      results = names.flat_map { |name| search(name) }.uniq { |item| item["id"] }
      exact = results.select { |item| normalized.include?(GameAlias.normalize(item["name"])) }
      matches = exact.filter_map do |item|
        details = game_details(item.fetch("id"))
        next if details && details["name"].present? && !normalized.include?(GameAlias.normalize(details["name"]))

        item.merge("release_date" => release_date(details), "steam_name" => details["name"]) if details
      end
      duplicate_name = Game.where(normalized_name: game.normalized_name).where.not(id: game.id).exists?
      selected = newest_match(matches)
      assigned_elsewhere = selected && GameSourceProfile.where(game_data_source: source,
        external_id: selected.fetch("id").to_s).where.not(game_id: game.id).exists?
      if assigned_elsewhere && selected["steam_name"].present?
        profile = GameSourceProfile.find_by!(game_data_source: source, external_id: selected.fetch("id").to_s)
        begin
          canonical = ReconcileSteamGame.new(game: game, profile: profile, steam_name: selected["steam_name"]).call
          GameSteamLookup.find_or_initialize_by(game_id: canonical.game_id).update!(
            status: :matched, searched_at: Time.current, error: nil,
            candidates: [selected.slice("id", "name", "release_date")])
          return canonical
        rescue ReconcileSteamGame::Conflict => e
          conflict_message = e.message
        end
      end
      conflict = matches.any? && (duplicate_name || assigned_elsewhere)
      status = conflict ? :ambiguous : (selected ? :matched : (matches.empty? ? :not_found : :ambiguous))

      profile = game.with_lock do
        profile = nil
        if status == :matched
          profile = GameSourceProfile.find_or_create_by!(game: game, game_data_source: source) do |record|
            record.external_id = selected.fetch("id").to_s
          end
        end
        lookup = GameSteamLookup.find_or_initialize_by(game: game)
        lookup.update!(status: status, searched_at: Time.current,
          error: conflict ? (conflict_message || "В каталоге есть одноимённая игра или AppID уже привязан к другой игре") : nil,
          candidates: (matches.presence || results).first(20).map { |item| item.slice("id", "name", "release_date") })
        profile
      end
      if profile && selected["steam_name"].present?
        ReconcileSteamGame.new(game: game, profile: profile, steam_name: selected["steam_name"]).call
      end
      profile
    rescue Collectors::PermanentError => e
      GameSteamLookup.find_or_initialize_by(game: game).update!(
        status: :failed, searched_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)
      )
      nil
    rescue StandardError => e
      GameSteamLookup.find_or_initialize_by(game: game).update!(
        status: :failed, searched_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)
      )
      raise
    end

    private

    attr_reader :game, :http

    def skipped_result?
      lookup = GameSteamLookup.find_by(game: game)
      lookup&.skipped? && game.updated_at <= lookup.searched_at &&
        !game.game_aliases.where("updated_at > ?", lookup.searched_at).exists?
    end

    def cached_result?
      lookup = GameSteamLookup.find_by(game: game)
      return false unless lookup
      return false if !lookup.not_found? && lookup.searched_at <= 24.hours.ago
      return false unless lookup.not_found? || lookup.ambiguous? ||
        (lookup.failed? && lookup.error.to_s.start_with?("GameIntelligence::Collectors::PermanentError:"))
      return false if game.updated_at > lookup.searched_at || game.game_aliases.where("updated_at > ?", lookup.searched_at).exists?

      true
    end

    def search(name)
      query = URI.encode_www_form(term: name, l: "english", cc: "US")
      data = JSON.parse(http.fetch("https://store.steampowered.com/api/storesearch/?#{query}"))
      raise Collectors::Error, "Invalid Steam search response" unless data["items"].is_a?(Array)

      data["items"].first(20).select { |item| item["id"].is_a?(Integer) && item["id"].positive? && item["name"].present? }
    rescue News::HttpClient::Error => e
      Collectors.raise_http_error(e)
    end

    def newest_match(matches)
      return matches.first if matches.one?
      return if matches.empty? || matches.any? { |item| item["release_date"].nil? }

      newest = matches.group_by { |item| item["release_date"] }.max_by(&:first).last
      newest.first if newest.one?
    end

    def release_date(details)
      info = details["release_date"]
      return if !info.is_a?(Hash) || info["coming_soon"] || info["date"].blank?

      Date.parse(info["date"]).iso8601
    rescue Date::Error
      nil
    end

    def game_details(id)
      data = JSON.parse(http.fetch("https://store.steampowered.com/api/appdetails?appids=#{id}&l=english&cc=US"))
      entry = data[id.to_s]
      return if entry.is_a?(Hash) && entry["success"] == false
      raise Collectors::Error, "Steam app details unavailable for #{id}" unless entry.is_a?(Hash) && entry["success"] == true

      entry["data"] if entry.dig("data", "type") == "game"
    rescue News::HttpClient::Error => e
      return if [404, 410].include?(e.status)

      Collectors.raise_http_error(e)
    end
  end
end
