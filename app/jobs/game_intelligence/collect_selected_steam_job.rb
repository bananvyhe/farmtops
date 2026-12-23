module GameIntelligence
  class CollectSelectedSteamJob
    include Sidekiq::Job

    def perform(article_id, profile_id)
      profile = GameSourceProfile.find_by(id: profile_id)
      return unless profile && profile.game_data_source.key == "steam"
      return unless NewsArticleGame.exists?(news_article_id: article_id, game_id: profile.game_id)
      return unless profile.game_data_source.config["enabled"] == true

      errors = []
      Collectors.for_source("steam").each do |collector|
        CollectJob.new.perform(article_id, profile_id, collector)
      rescue StandardError => e
        errors << e
      end
      raise errors.first if errors.any?
      raise Collectors::Error, "Steam collection is still running" if profile.game_collection_runs
        .where(news_article_id: article_id, status: "running").exists?

      article = NewsArticle.find_by(id: article_id)
      CaptureNewsSnapshot.new(article: article, game: profile.game).capture_collection! if article
    end
  end
end
