module GameIntelligence
  class GameMatcher
    AUTO_THRESHOLD = 0.9
    MINIMUM_GAP = 0.08
    GENERIC_NAMES = %w[arena multiplayer game games alpha beta shooter brawler simulator survival].freeze

    def self.ambiguous?(candidates)
      first, second = candidates
      first.present? && second.present? && first.fetch("score").to_f - second.fetch("score").to_f < MINIMUM_GAP
    end

    def initialize(article:)
      @article = article
    end

    def call
      return if article.news_article_game.present? || article.game_match_review.present?

      if CompanyNewsContext.call(article.source_title.presence || article.title)
        article.with_lock do
          return if article.reload.news_article_game.present? || article.game_match_review.present?

          article.create_game_match_review!(candidates: [])
        end
        return
      end

      context = AddonGameContext.new(title: article.source_title.presence || article.title,
        preview: article.source_preview_text.presence || article.preview_text)
      if context.addon?
        parent = context.parent_game
        article.with_lock do
          return if article.reload.news_article_game.present? || article.game_match_review.present?

          if parent
            article.create_news_article_game!(game: parent, request_id: "matcher:#{article.id}",
              identified_game_name: parent.name, slug: parent.slug, confidence: 1,
              model: "addon_parent", raw_response: { "basis" => "explicit_addon_parent" })
          else
            article.create_game_match_review!(candidates: [], recognition_requested_at: Time.current)
          end
        end
        return
      end

      if (game = NumberedGameTitle.new(title: article.source_title.presence || article.title).resolve)
        article.with_lock do
          return if article.reload.news_article_game.present? || article.game_match_review.present?

          article.create_news_article_game!(game: game, request_id: "matcher:#{article.id}",
            identified_game_name: game.name, slug: game.slug, confidence: 1,
            model: "numbered_title", raw_response: { "basis" => "numbered_game_title" })
        end
        return
      end

      candidates = candidates_for_article
      article.with_lock do
        return if article.reload.news_article_game.present? || article.game_match_review.present?

        best, second = candidates
        if best && best.fetch("score") >= AUTO_THRESHOLD &&
            (!second || best.fetch("score") - second.fetch("score") >= MINIMUM_GAP)
          game = Game.find(best.fetch("game_id"))
          article.create_news_article_game!(game: game, request_id: "matcher:#{article.id}",
            identified_game_name: game.name, slug: game.slug, confidence: best.fetch("score"),
            model: "name_matcher", raw_response: { "candidates" => candidates })
        else
          article.create_game_match_review!(
            candidates: candidates,
            recognition_requested_at: self.class.ambiguous?(candidates) ? nil : Time.current
          )
        end
      end
    end

    def refresh_review!(review)
      candidates = candidates_for_article
      review.with_lock do
        return unless review.pending? && review.ambiguous?

        article.with_lock do
          article.reload
          return if article.news_article_game&.game_id.present?

          best, second = candidates
          review.update!(candidates: candidates)
          if best && best.fetch("score") >= AUTO_THRESHOLD &&
              (!second || best.fetch("score") - second.fetch("score") >= MINIMUM_GAP)
            game = Game.find(best.fetch("game_id"))
            article_game = article.news_article_game || article.build_news_article_game
            article_game.update!(game: game, request_id: "matcher:#{article.id}",
              identified_game_name: game.name, slug: game.slug, confidence: best.fetch("score"),
              model: "name_matcher", raw_response: { "candidates" => candidates })
            review.update!(status: :resolved, resolved_game: game, reviewed_at: Time.current)
            :resolved
          elsif !self.class.ambiguous?(candidates) && !review.recognition_requested_at
            :recognize
          end
        end
      end
    end

    def candidates_for_article
      title = normalize(article.source_title.presence || article.title)
      preview = normalize(article.source_preview_text.presence || article.preview_text)
      body = normalize(article.source_body_text.presence || article.body_text)
      candidates = []
      non_game_names = NonGameNames.new
      Game.includes(:game_aliases).find_each do |game|
        next if non_game_names.include?(game.name)

        names = [game.name, *game.game_aliases.map(&:name)].reject { |name| non_game_names.include?(name) }
          .map { |name| normalize(name) }.reject(&:blank?).uniq
        score = names.map do |name|
          if title == name
            1.0
          elsif GENERIC_NAMES.include?(name)
            0
          elsif contains?(title, name)
            0.96
          elsif contains?(preview, name)
            0.82
          elsif contains?(body, name)
            0.70
          else
            0
          end
        end.max.to_f
        candidates << { "game_id" => game.id, "name" => game.name, "score" => score } if score.positive?
      end
      candidates = candidates.reject do |candidate|
        short = normalize(candidate.fetch("name"))
        candidates.any? do |other|
          long = normalize(other.fetch("name"))
          candidate != other && candidate.fetch("score") >= 0.96 && other.fetch("score") >= candidate.fetch("score") &&
            long != short && contains?(title, long) && contains?(long, short)
        end
      end
      candidates.sort_by { |candidate| [-candidate.fetch("score"), candidate.fetch("game_id")] }.first(10)
    end

    private

    attr_reader :article

    def normalize(value)
      GameAlias.normalize(value)
    end

    def contains?(text, name)
      " #{text} ".include?(" #{name} ")
    end
  end
end
