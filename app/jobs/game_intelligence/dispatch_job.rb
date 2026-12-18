module GameIntelligence
  class DispatchJob
    include Sidekiq::Job

    def perform(article_id, game_id)
      return unless NewsArticleGame.exists?(news_article_id: article_id, game_id: game_id)

      article = NewsArticle.find_by(id: article_id)
      game = Game.find_by(id: game_id)
      return unless article && game

      CaptureNewsSnapshot.new(article: article, game: game).call
      begin
        SteamGameLookup.new(game: game).call
      rescue StandardError => e
        lookup_error = e
      end

      GameSourceProfile.includes(:game_data_source).where(game_id: game_id).find_each do |profile|
        next unless profile.game_data_source.config["enabled"] == true

        Collectors.for_source(profile.game_data_source.key).each do |collector|
          CollectJob.perform_async(article_id, profile.id, collector)
        end
      end
      raise lookup_error if lookup_error
    end
  end
end
