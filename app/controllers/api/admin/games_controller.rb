module Api
  module Admin
    class GamesController < BaseController
      before_action :ensure_authenticated!
      before_action :ensure_admin!

      def index
        scope = Game.order(:name, :id)
        if params[:q].present?
          query = ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip)
          scope = scope.where("name ILIKE ?", "%#{query}%")
        end
        page = [params[:page].to_i, 1].max
        games = scope.offset((page - 1) * 30).limit(31).to_a
        render json: { games: games.first(30).map { |game| game.as_json(only: %i[id name slug]) },
          has_more: games.size > 30 }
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
