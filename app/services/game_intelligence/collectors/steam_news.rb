module GameIntelligence
  module Collectors
    class SteamNews < SteamBase
      def call(profile)
        response = json("https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/",
          appid: app_id(profile), count: 20, maxlength: 300)
        items = response.dig("appnews", "newsitems")
        raise Error, "Steam news unavailable" unless items.is_a?(Array)

        events = items.filter_map do |item|
          next unless item["gid"].present? && item["date"].to_i.positive?

          { external_id: item["gid"].to_s, kind: "steam_news", occurred_at: Time.at(item["date"].to_i).utc,
            metadata: { "title" => item["title"].to_s, "url" => item["url"].to_s } }
        end
        Result.new(events: events)
      end
    end
  end
end
