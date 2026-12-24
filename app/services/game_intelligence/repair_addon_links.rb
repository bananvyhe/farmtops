module GameIntelligence
  class RepairAddonLinks
    def call(apply: false)
      results = []
      NewsArticleGame.where.not(game_id: nil).includes(:game, :news_article).find_each do |link|
        article = link.news_article
        context = AddonGameContext.new(title: article.source_title.presence || article.title,
          preview: article.source_preview_text.presence || article.preview_text)
        next unless context.addon? && context.addon_name?(link.game.name)

        parent = context.parent_game
        next unless parent && parent.id != link.game_id
        next if article.news_game_snapshot&.game_snapshot&.metrics.present?

        old_game_id = link.game_id
        if apply
          changed = link.with_lock do
            next unless link.game && context.addon_name?(link.game.reload.name)
            next if article.reload.news_game_snapshot&.game_snapshot&.metrics.present?

            link.update!(game: parent, identified_game_name: parent.name, slug: parent.slug,
              model: "addon_parent", confidence: 1, external_game_id: nil)
          end
          next unless changed
        end
        results << { article_id: article.id, old_game_id: old_game_id, parent_game_id: parent.id }
      end
      results
    end
  end
end
