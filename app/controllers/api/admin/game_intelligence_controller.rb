module Api
  module Admin
    class GameIntelligenceController < BaseController
      before_action :ensure_authenticated!
      before_action :ensure_admin!
      rescue_from ActiveRecord::RecordInvalid do |error|
        render json: { errors: error.record.errors.full_messages }, status: :unprocessable_entity
      end
      rescue_from ActiveRecord::DeleteRestrictionError, ActiveRecord::InvalidForeignKey do
        render json: { error: "Запись используется" }, status: :unprocessable_entity
      end

      def index
        render json: {
          sources: GameDataSource.order(:key).map { |s| { id: s.id, key: s.key, name: s.name, enabled: s.config["enabled"] == true } },
          profiles: GameSourceProfile.includes(:game, :game_data_source).order(:id).map { |p|
            { id: p.id, game_id: p.game_id, game: p.game.name, source_id: p.game_data_source_id,
              source: p.game_data_source.key, external_id: p.external_id, feed_url: p.metadata["feed_url"],
              observations: p.game_metric_observations.count, events: p.game_events.count }
          },
          runs: GameCollectionRun.order(created_at: :desc).limit(100).map { |r|
            { id: r.id, article_id: r.news_article_id, collector: r.collector,
              status: r.legacy_unavailable_players? ? "skipped" : r.status,
              error: r.legacy_unavailable_players? ? r.players_unavailable_message : r.error, finished_at: r.finished_at }
          },
          daily_runs: GameDailyCollectionRun.includes(game_source_profile: :game).order(created_at: :desc).limit(100).map { |r|
            { id: r.id, game: r.game_source_profile.game.name, date: r.collection_date,
              collector: r.collector, status: r.status, error: r.error }
          },
          reviews: GameMatchReview.pending.includes(:news_article).order(:id).limit(100).map { |r|
            { id: r.id, article_id: r.news_article_id, title: r.news_article.title, candidates: r.candidates,
              recognition_error: r.recognition_error, recognition_finished_at: r.recognition_finished_at,
              ambiguous: r.ambiguous?,
              recognized_name: r.news_article.news_article_game&.identified_game_name }
          },
          aliases: GameAlias.includes(:game).order(:id).map { |a| { id: a.id, game: a.game.name, name: a.name } },
          steam_lookups: GameSteamLookup.includes(:game)
            .where(status: "ambiguous")
            .where.not(game_id: GameSourceProfile.joins(:game_data_source)
              .where(game_data_sources: { key: "steam" }).select(:game_id))
            .order(searched_at: :desc).limit(100).map { |lookup|
              { game: lookup.game.name, game_id: lookup.game_id, status: lookup.status,
              candidates: lookup.candidates, error: lookup.error,
              articles: NewsArticle.joins(:news_article_game).where(news_article_games: { game_id: lookup.game_id })
                .recent.limit(5).map { |article| { id: article.id, title: article.title } } }
            }
        }
      end

      def save_source
        source = params[:id].present? ? GameDataSource.find(params[:id]) : GameDataSource.new
        key = params.require(:key)
        unless GameIntelligence::Collectors::REGISTRY.key?(key)
          return render json: { error: "Неизвестный сборщик" }, status: :unprocessable_entity
        end
        source.assign_attributes(key: key, name: params.require(:name),
          config: source.config.to_h.merge("enabled" => ActiveModel::Type::Boolean.new.cast(params[:enabled]) == true))
        source.save!
        render json: { id: source.id }
      end

      def save_profile
        profile = params[:id].present? ? GameSourceProfile.find(params[:id]) : GameSourceProfile.new
        profile.assign_attributes(game_id: params.require(:game_id), game_data_source_id: params.require(:source_id),
          external_id: params.require(:external_id))
        profile.metadata = profile.metadata.to_h.merge("feed_url" => params[:feed_url]) if params.key?(:feed_url)
        profile.save!
        render json: { id: profile.id }
      end

      def delete_profile
        GameSourceProfile.find(params[:id]).destroy!
        head :no_content
      end

      def save_alias
        record = GameAlias.create!(game_id: params.require(:game_id), name: params.require(:name))
        render json: { id: record.id }
      end

      def delete_alias
        GameAlias.find(params[:id]).destroy!
        head :no_content
      end

      def resolve_review
        GameMatchReview.find(params[:id]).resolve!(Game.find(params.require(:game_id)))
        head :no_content
      end

      def dismiss_review
        GameMatchReview.find(params[:id]).update!(status: :dismissed, reviewed_at: Time.current)
        head :no_content
      end

      def recognize
        review = GameMatchReview.find(params[:id])
        article = review.news_article
        unless GameIntelligence::CompanyNewsContext.call(article.source_title.presence || article.title) ||
            GameIntelligence::AddonGameContext.new(title: article.source_title.presence || article.title,
            preview: article.source_preview_text.presence || article.preview_text).addon?
          game = GameIntelligence::NumberedGameTitle.new(title: article.source_title.presence || article.title).resolve
          if game && review.pending?
            review.resolve!(game)
            return render json: { queued: false, resolved: true }
          end
        end
        queued = review.request_recognition!
        render json: { queued: queued }
      end

      def retry_run
        run = GameCollectionRun.find(params[:id])
        if run.legacy_unavailable_players?
          run.mark_players_unavailable!
          return render json: { queued: false }
        end
        return render json: { queued: false } if run.skipped?

        if run.failed? && run.error.to_s.start_with?("GameIntelligence::Collectors::PermanentError:")
          run.update!(status: :pending, error: nil)
        end
        GameIntelligence::CollectJob.perform_async(run.news_article_id, run.game_source_profile_id, run.collector)
        render json: { queued: true }
      end

      def select_steam_candidate
        result = GameIntelligence::SelectSteamCandidate.new(game: Game.find(params[:game_id]),
          app_id: params.require(:app_id), article_id: params[:article_id]).call
        render json: result
      rescue GameIntelligence::SelectSteamCandidate::Unavailable => e
        render json: { error: e.message }, status: :service_unavailable
      rescue GameIntelligence::SelectSteamCandidate::Error => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def skip_steam_lookup
        lookup = GameSteamLookup.find_by!(game_id: params[:game_id])
        lookup.with_lock do
          return render json: { error: "Профиль уже найден" }, status: :unprocessable_entity if lookup.matched?
          lookup.update!(status: :skipped, searched_at: Time.current, error: nil)
        end
        head :no_content
      end
    end
  end
end
