require "securerandom"

module News
  class ArticleGameIdentifier
    def initialize(article:, client: News::GameIdentification::Client.new, logger: Rails.logger)
      @article = article
      @client = client
      @logger = logger
    end

    def call(request_id: SecureRandom.uuid, raise_errors: false, retry_unknown: false)
      return article if article.news_article_game.present? && (!retry_unknown || article.news_article_game.game_id.present?)
      return article if identification_text.blank?

      result = client.identify_game(
        request_id: request_id,
        article_id: article.id,
        title: source_title,
        preview_text: source_preview_text,
        body_text: identification_body_text
      )
      article.with_lock do
        article.reload
        existing = article.news_article_game
        review = article.game_match_review
        allowed = existing.blank? || (retry_unknown && existing.game_id.blank?)
        apply_result!(result) if allowed && (!review || review.pending?)
      end
      article
    rescue News::GameIdentification::Error => e
      logger.warn("[News::ArticleGameIdentifier] game identification failed for #{article.canonical_url}: #{e.message}")
      raise if raise_errors

      article
    end

    private

    attr_reader :article, :client, :logger

    def source_body_text
      article.source_body_text.presence
    end

    def identification_text
      [source_title, source_preview_text, source_body_text.presence || article.body_text.to_s].filter_map(&:presence).join("\n\n")
    end

    def identification_body_text
      source_body_text.presence || article.body_text.to_s.presence || [source_title, source_preview_text].filter_map(&:presence).join("\n\n")
    end

    def source_title
      article.source_title.presence || article.title.to_s
    end

    def source_preview_text
      article.source_preview_text.presence || article.preview_text.to_s
    end

    def apply_result!(result)
      identified_game_name = result.identified_game_name.to_s.strip.presence || "unknown"
      slug = result.slug.to_s.strip.presence || normalized_slug(identified_game_name)
      company_news = GameIntelligence::CompanyNewsContext.call(source_title) ||
        GameIntelligence::NonGameNames.new.include?(identified_game_name)
      if company_news
        identified_game_name = "unknown"
        slug = nil
      end
      context = GameIntelligence::AddonGameContext.new(title: source_title, preview: source_preview_text)
      parent = context.parent_game if context.addon? && identified_game_name != "unknown"
      numbered_game = GameIntelligence::NumberedGameTitle.new(title: source_title).resolve if !company_news && !context.addon? && result.status.to_s == "ok"
      title_name = GameIntelligence::TitleGameName.call(source_title) if result.status.to_s == "ok" && !context.addon?
      use_title = title_name && GameAlias.normalize(title_name) != GameAlias.normalize(identified_game_name)
      if company_news
        game = nil
      elsif parent
        identified_game_name = parent.name
        slug = parent.slug
        game = parent
      elsif numbered_game
        game = numbered_game
        identified_game_name = game.name
        slug = game.slug
      elsif context.addon? && context.addon_name?(identified_game_name)
        identified_game_name = "unknown"
        slug = nil
      elsif use_title
        identified_game_name = title_name
        slug = normalized_slug(title_name)
        game = game_for_result(title_name, slug, nil)
      elsif confident_result?(result, identified_game_name)
        slug = normalized_slug(identified_game_name) if context.addon?
        game = game_for_result(identified_game_name, slug, context.addon? ? nil : result.external_game_id)
      end

      article_game = article.news_article_game || article.build_news_article_game
      article_game.update!(
        game: game,
        request_id: result.request_id.presence || article_game.request_id.presence || SecureRandom.uuid,
        identified_game_name: identified_game_name,
        confidence: company_news ? 0 : (parent || numbered_game ? 1 : (use_title ? 0.95 : result.confidence)),
        model: company_news ? "company_news" : (parent ? "addon_parent" : (numbered_game ? "numbered_title" : (use_title ? "title_pattern" : result.model.presence))),
        external_game_id: (result.external_game_id.presence unless company_news || numbered_game || use_title || context.addon? || identified_game_name == "unknown"),
        slug: slug,
        raw_response: result_to_raw_response(result).merge("title_match" => (title_name if use_title)).compact
      )
    end

    def confident_result?(result, identified_game_name)
      return false if identified_game_name.casecmp("unknown").zero?
      return false unless result.status.to_s == "ok"

      confidence = Float(result.confidence, exception: false)
      confidence.present? && confidence >= minimum_confidence
    end

    def minimum_confidence
      value = ENV.fetch("NEWS_GAME_ID_MIN_CONFIDENCE", "0.8").to_f
      value.clamp(0.0, 1.0)
    end

    def game_for_result(identified_game_name, slug, external_game_id)
      return nil if identified_game_name.casecmp("unknown").zero?

      game = Game.find_or_match_by_identified_name!(
        identified_game_name: identified_game_name,
        slug: slug,
        external_game_id: external_game_id
      )

      updates = {}
      updates[:name] = identified_game_name if game.name.blank?
      updates[:external_game_id] = external_game_id if external_game_id.present? && game.external_game_id.blank?
      updates[:normalized_name] = normalized_name(identified_game_name) if game.respond_to?(:normalized_name) && game.normalized_name.blank?
      game.update!(updates) if updates.present?
      game
    end

    def normalized_slug(value)
      value.to_s.parameterize
    end

    def normalized_name(value)
      value.to_s.downcase.strip
    end

    def result_to_raw_response(result)
      {
        "request_id" => result.request_id,
        "article_id" => result.article_id,
        "status" => result.status,
        "identified_game_name" => result.identified_game_name,
        "confidence" => result.confidence,
        "model" => result.model,
        "external_game_id" => result.external_game_id,
        "slug" => result.slug,
        "error" => result.error
      }.compact
    end
  end
end
