module GameIntelligence
  module Collectors
    class SteamStoreDetails < SteamBase
      def call(profile)
        id = app_id(profile)
        response = json("https://store.steampowered.com/api/appdetails", appids: id, l: "english", cc: "US")
        entry = response[id]
        raise PermanentError, "Steam app #{id} unavailable" if entry.is_a?(Hash) && entry["success"] == false
        raise Error, "Steam store details unavailable" unless entry.is_a?(Hash) && entry["success"] == true && entry["data"].is_a?(Hash)

        data = entry.fetch("data")
        details = data.slice("name", "type", "is_free", "release_date", "developers", "publishers", "genres")
        Result.new(profile_metadata: { "store_details" => details })
      end
    end
  end
end
