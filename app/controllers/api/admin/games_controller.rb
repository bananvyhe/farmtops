module Api
  module Admin
    class GamesController < BaseController
      before_action :ensure_authenticated!
      before_action :ensure_admin!

      def index
        sort = %w[name id created_at].include?(params[:sort]) ? params[:sort] : "name"
        direction = params[:order] == "desc" ? :desc : :asc
        scope = Game.order(sort => direction).order(:id)
        if params[:q].present?
          query = ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip)
          scope = scope.where("name ILIKE :q OR slug ILIKE :q", q: "%#{query}%")
        end
        scope = scope.where.not(id: NewsArticleGame.where.not(game_id: nil).select(:game_id)) if params[:without_articles] == "true"
        page = [params[:page].to_i, 1].max
        per_page = params[:per_page].to_i
        per_page = 30 unless [25, 30, 50, 100].include?(per_page)
        total = scope.count
        games = scope.offset((page - 1) * per_page).limit(per_page).to_a
        ids = games.map(&:id)
        articles = NewsArticleGame.where(game_id: ids).group(:game_id).count
        bookmarks = NewsGameBookmark.where(game_id: ids).group(:game_id).count
        shards = Shard.where(game_id: ids).group(:game_id).count
        profiles = GameSourceProfile.where(game_id: ids).group(:game_id).count
        render json: { games: games.map { |game|
          game.as_json(only: %i[id name slug created_at]).merge(
            articles: articles[game.id].to_i, bookmarks: bookmarks[game.id].to_i,
            shards: shards[game.id].to_i, profiles: profiles[game.id].to_i
          )
        }, total: total, has_more: page * per_page < total }
      end

      def show
        game = Game.find(params[:id])
        render json: { game: game.as_json(only: %i[id name slug]),
          impact: GameIntelligence::DeleteGame.new(game: game).impact,
          articles: NewsArticle.joins(:news_article_game).where(news_article_games: { game_id: game.id })
            .order(id: :desc).limit(20).pluck(:id, :title).map { |id, title| { id: id, title: title } } }
      end

      def destroy
        game = Game.find(params[:id])
        unless params[:confirmation] == game.name
          return render json: { error: "Введите точное название игры для подтверждения" }, status: :unprocessable_entity
        end

        GameIntelligence::DeleteGame.new(game: game).call
        head :no_content
      rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey, ActiveRecord::RecordInvalid => e
        Rails.logger.error("[Admin::Games] deletion failed for game #{params[:id]}: #{e.class}: #{e.message}")
        render json: { error: "Удаление не выполнено. Проверьте связанные записи." }, status: :unprocessable_entity
      end
    end
  end
end
