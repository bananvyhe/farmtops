module GameIntelligence
  module Collectors
    class SteamCurrentPlayers < SteamBase
      def call(profile)
        response = json("https://api.steampowered.com/ISteamUserStats/GetNumberOfCurrentPlayers/v1/", appid: app_id(profile))
        data = response["response"]
        raise Error, "Steam players response unavailable" unless data.is_a?(Hash) && data["result"] == 1

        Result.new(metrics: { "steam.current_players" => [count(data["player_count"]), "count"] })
      rescue PermanentError => e
        raise Unavailable, "Steam не предоставляет число игроков" if e.message.match?(/HTTP (404|410)\b/)

        raise
      end
    end
  end
end
