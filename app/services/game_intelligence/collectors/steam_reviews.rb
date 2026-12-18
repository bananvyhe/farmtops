module GameIntelligence
  module Collectors
    class SteamReviews < SteamBase
      def call(profile)
        input = { appid: app_id(profile).to_i, languages: ["all"], review_type: 0,
          purchase_type: 1, filter: 1, num_per_page: 1 }
        response = json("https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/",
          input_json: JSON.generate(input))
        summary = response.fetch("response", response)["query_summary"]
        raise Error, "Steam review summary unavailable" unless summary.is_a?(Hash)

        Result.new(metrics: {
          "steam.reviews_total" => [count(summary["total_reviews"]), "count"],
          "steam.reviews_positive" => [count(summary["total_positive"]), "count"],
          "steam.reviews_negative" => [count(summary["total_negative"]), "count"]
        })
      end
    end
  end
end
