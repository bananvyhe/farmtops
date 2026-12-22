module GameIntelligence
  module Collectors
    class SteamReviewExcerpts < SteamBase
      def call(profile)
        id = app_id(profile)
        reviews = [true, false].flat_map do |positive|
          input = { appid: id.to_i, languages: ["all"], review_type: positive ? 1 : 2,
            purchase_type: 1, filter: 1, num_per_page: 5 }
          response = json("https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/",
            input_json: JSON.generate(input))
          data = response.fetch("response", response)
          items = data["reviews"]
          next [] if items.nil? && data["total_matching"] == 0
          raise Error, "Steam reviews unavailable" unless items.is_a?(Array)

          items.filter_map do |item|
            next unless item["voted_up"] == positive && item["recommendationid"].present?
            next unless item["timestamp_created"].to_i.positive?

            text = ActionController::Base.helpers.strip_tags(item["review"].to_s)
              .gsub(/\[\/?[a-z][^\]]*\]/i, " ").squish.truncate(280)
            next if text.blank?

            author = item.dig("author", "steamid").to_s
            url = author.match?(/\A\d+\z/) ? "https://steamcommunity.com/profiles/#{author}/recommended/#{id}/" : nil
            { external_id: item["recommendationid"].to_s, excerpt: text, positive: positive,
              language: item["language"], source_url: url, reviewed_at: Time.at(item["timestamp_created"].to_i).utc }
          end.first(2)
        end
        Result.new(reviews: reviews)
      end
    end
  end
end
