module GameIntelligence
  class DeleteGame
    def initialize(game:)
      @game = game
    end

    def impact
      shard_ids = Shard.where(game_id: game.id).select(:id)
      profile_ids = GameSourceProfile.where(game_id: game.id).select(:id)
      snapshot_ids = GameSnapshot.where(game_id: game.id).select(:id)
      bot_messages = ShardBotChatMessage.table_exists? ? ShardBotChatMessage.where(shard_id: shard_ids).count : 0
      {
        articles: NewsArticleGame.where(game_id: game.id).count,
        bookmarks: NewsGameBookmark.where(game_id: game.id).count,
        shards: Shard.where(game_id: game.id).count,
        layers: ShardLayer.where(shard_id: shard_ids).count,
        memberships: ShardLayerMembership.where(shard_id: shard_ids).count,
        messages: ShardChatMessage.where(shard_id: shard_ids).count + bot_messages,
        profiles: GameSourceProfile.where(game_id: game.id).count,
        collection_runs: GameCollectionRun.where(game_source_profile_id: profile_ids).count,
        observations: GameMetricObservation.where(game_source_profile_id: profile_ids).count,
        excerpts: GameReviewExcerpt.where(game_source_profile_id: profile_ids).count,
        events: GameEvent.where(game_id: game.id).count,
        snapshots: GameSnapshot.where(game_id: game.id).count,
        article_snapshots: NewsGameSnapshot.where(game_snapshot_id: snapshot_ids).count,
        aliases: GameAlias.where(game_id: game.id).count,
        steam_lookups: GameSteamLookup.where(game_id: game.id).count
      }
    end

    def call
      Game.transaction do
        game.lock!
        article_ids = NewsArticleGame.where(game_id: game.id).pluck(:news_article_id)
        NewsArticle.where(id: article_ids).order(:id).lock.each do |article|
          # A dismissed review prevents automatic matching from recreating the bad link.
          review = GameMatchReview.find_or_initialize_by(news_article_id: article.id)
          review.update!(status: :dismissed, resolved_game_id: nil, candidates: [], reviewed_at: Time.current,
            recognition_requested_at: nil, recognition_started_at: nil, recognition_finished_at: nil, recognition_error: nil)
          NewsArticleGame.where(news_article_id: article.id, game_id: game.id).destroy_all
        end

        candidates = GameMatchReview.where("candidates @> ?::jsonb OR candidates @> ?::jsonb OR resolved_game_id = ?",
          [{ game_id: game.id }].to_json, [{ game_id: game.id.to_s }].to_json, game.id)
        candidates.find_each do |review|
          remaining = review.candidates.reject { |candidate| candidate["game_id"].to_s == game.id.to_s }
          attrs = { candidates: remaining }
          attrs.merge!(resolved_game_id: nil, status: :dismissed, reviewed_at: Time.current) if review.resolved_game_id == game.id
          review.update!(attrs)
        end
        game.destroy!
      end
    end

    private

    attr_reader :game
  end
end
