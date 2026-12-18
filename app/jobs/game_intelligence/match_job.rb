module GameIntelligence
  class MatchJob
    include Sidekiq::Job

    def perform(article_id)
      article = NewsArticle.find_by(id: article_id)
      GameMatcher.new(article: article).call if article
    end
  end
end
