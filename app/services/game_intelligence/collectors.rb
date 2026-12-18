module GameIntelligence
  module Collectors
    Result = Struct.new(:metrics, :events, :profile_metadata, :reviews, keyword_init: true)
    class Error < StandardError; end

    REGISTRY = {
      "steam" => %w[steam_current_players steam_reviews steam_news steam_store_details steam_review_excerpts],
      "rss" => %w[rss]
    }.freeze

    def self.for_source(key)
      REGISTRY.fetch(key, [])
    end

    def self.build(key)
      {
        "steam_current_players" => SteamCurrentPlayers,
        "steam_reviews" => SteamReviews,
        "steam_review_excerpts" => SteamReviewExcerpts,
        "steam_news" => SteamNews,
        "steam_store_details" => SteamStoreDetails,
        "rss" => Rss
      }.fetch(key).new
    end
  end
end
