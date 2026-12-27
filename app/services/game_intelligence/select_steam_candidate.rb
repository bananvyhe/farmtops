require "json"

module GameIntelligence
  class SelectSteamCandidate
    class Error < StandardError; end
    class Unavailable < Error; end

    def initialize(game:, app_id:, article_id: nil, http: News::HttpClient.new)
      @game, @app_id, @article_id, @http = game, app_id.to_s, article_id, http
    end

    def call
      raise Error, "Некорректный AppID" unless app_id.match?(/\A[1-9]\d*\z/)
      lookup = GameSteamLookup.find_by(game: game)
      candidate = Array(lookup&.candidates).find { |item| item["id"].to_s == app_id }
      raise Error, "Кандидат отсутствует в результатах поиска" unless candidate

      source = GameDataSource.find_by!(key: "steam")
      raise Error, "Источник Steam выключен" unless source.config["enabled"] == true
      article = if article_id.present?
        NewsArticle.joins(:news_article_game).where(news_article_games: { game_id: game.id }).find_by(id: article_id) ||
          (raise Error, "Новость не связана с этой игрой")
      else
        NewsArticle.joins(:news_article_game).where(news_article_games: { game_id: game.id }).recent.first
      end
      existing = GameSourceProfile.find_by(game_data_source: source, external_id: app_id)
      if existing && existing.game_id != game.id
        steam_name = verify_candidate!(candidate)
        begin
          profile = ReconcileSteamGame.new(game: game, profile: existing, steam_name: steam_name).call
        rescue ReconcileSteamGame::Conflict => e
          raise Error, e.message
        end
        GameSteamLookup.find_or_initialize_by(game_id: profile.game_id).update!(
          status: :matched, searched_at: Time.current, error: nil, candidates: [candidate])
        CollectSelectedSteamJob.perform_async(article.id, profile.id) if article
        return { profile_id: profile.id, game_id: profile.game_id, article_id: article&.id, queued: article.present? }
      end
      verify_candidate!(candidate) unless existing

      profile = nil
      game.with_lock do
        current = GameSourceProfile.lock.find_by(game: game, game_data_source: source)
        profile = GameSourceProfile.lock.find_by(game_data_source: source, external_id: app_id)
        raise Error, "AppID уже связан с другой игрой" if profile && profile.game_id != game.id
        if current && current.external_id != app_id
          raise Error, "У игры уже есть профиль Steam. Существующий профиль не перезаписывается"
        end
        profile ||= GameSourceProfile.new(game: game, game_data_source: source, external_id: app_id)
        profile.save!
        lookup.update!(status: :matched, searched_at: Time.current, error: nil)
      end
      CollectSelectedSteamJob.perform_async(article.id, profile.id) if article
      { profile_id: profile.id, article_id: article&.id, queued: article.present? }
    end

    private

    attr_reader :game, :app_id, :article_id, :http

    def verify_candidate!(candidate)
      body = JSON.parse(http.fetch("https://store.steampowered.com/api/appdetails?appids=#{app_id}&l=english&cc=US"))
      entry = body[app_id]
      raise Unavailable, "Steam не подтвердил AppID. Попробуйте позже" unless entry.is_a?(Hash) && entry["success"] == true

      details = entry["data"]
      unless details.is_a?(Hash) && details["type"] == "game" && GameAlias.normalize(details["name"]) == GameAlias.normalize(candidate["name"])
        raise Error, "Название или тип приложения Steam не совпадает с кандидатом"
      end
      details["name"]
    rescue News::HttpClient::Error, JSON::ParserError => e
      raise Unavailable, "Не удалось проверить AppID в Steam: #{e.message}"
    end
  end
end
