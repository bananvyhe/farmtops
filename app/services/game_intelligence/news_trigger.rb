module GameIntelligence
  class NewsTrigger
    def self.enqueue_if_fresh(article)
      published = article.published_at || article.fetched_at
      return unless published && published >= freshness_window.ago && published <= Time.current

      game_id = article.news_article_game&.game_id
      DispatchJob.perform_async(article.id, game_id) if game_id
    rescue StandardError => e
      Rails.logger.error("[GameIntelligence] Could not enqueue article #{article.id}: #{e.class}: #{e.message}")
    end

    def self.freshness_window
      hours = ENV.fetch("GAME_INTELLIGENCE_FRESH_HOURS", "24").to_i
      (hours.positive? ? hours : 24).hours
    end
  end
end
