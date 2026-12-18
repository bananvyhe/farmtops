module GameIntelligence
  class LatestSteamReviews
    def initialize(game:)
      @game = game
    end

    def call
      return unless @game

      scope = GameReviewExcerpt.joins(game_source_profile: :game_data_source)
        .where(game_source_profiles: { game_id: @game.id }, game_data_sources: { key: "steam" })
        .order(reviewed_at: :desc, id: :desc)
      [true, false].flat_map do |positive|
        scope.where(positive: positive).limit(2).map do |review|
          { excerpt: review.excerpt, positive: review.positive, reviewed_at: review.reviewed_at,
            language: review.language, source_url: review.source_url }
        end
      end
    end
  end
end
