module GameIntelligence
  class ResolveSteamProfileJob
    include Sidekiq::Job

    def perform(game_id)
      game = Game.find_by(id: game_id)
      source = GameDataSource.find_by(key: "steam")
      return unless game && source && source.config["enabled"] == true
      article = NewsArticle.joins(:news_article_game)
        .where(news_article_games: { game_id: game.id }).recent.first
      unless article
        GameSteamLookup.pending.where(game_id: game.id).update_all(status: "skipped", searched_at: Time.current)
        return
      end

      profile = GameSourceProfile.find_by(game: game, game_data_source: source)
      GameSteamLookup.pending.where(game_id: game.id).update_all(status: "matched", searched_at: Time.current) if profile
      profile ||= SteamGameLookup.new(game: game, refresh: true).call
      CollectSelectedSteamJob.perform_async(article.id, profile.id) if profile
    end
  end
end
