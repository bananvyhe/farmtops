module GameIntelligence
  class ReconcileSteamGame
    class Conflict < StandardError; end

    def initialize(game:, profile:, steam_name:)
      @game, @profile, @steam_name = game, profile, steam_name.to_s.strip
    end

    # Keep the existing AppID owner and its collected history.
    def call
      raise Conflict, "Steam не подтвердил название" if steam_name.blank?

      Game.transaction do
        owner_id = profile.game_id
        locked = Game.where(id: [game.id, owner_id]).order(:id).lock.index_by(&:id)
        source = locked.fetch(game.id)
        owner = locked.fetch(owner_id)
        profile.lock!
        raise Conflict, "Привязка AppID изменилась" unless profile.game_id == owner.id
        names = [source.name, *source.game_aliases.pluck(:name)].map { |name| GameAlias.normalize(name) }
        if source.id != owner.id && !names.include?(GameAlias.normalize(steam_name))
          raise Conflict, "Название Steam не совпадает с игрой"
        end

        if source.id != owner.id
          if source.news_game_bookmarks.exists? || source.shards.exists? || source.game_source_profiles.exists? ||
              source.game_events.exists? || source.game_snapshots.exists?
            raise Conflict, "У дубликата есть собственные данные. Требуется ручная проверка"
          end
          if source.external_game_id.present? && owner.external_game_id.present? &&
              source.external_game_id != owner.external_game_id
            raise Conflict, "У записей разные внешние идентификаторы"
          end
          owner.update!(external_game_id: source.external_game_id) if owner.external_game_id.blank? && source.external_game_id.present?
          source.news_article_games.find_each do |link|
            link.update!(game: owner, identified_game_name: steam_name, slug: owner.slug, model: "steam_canonical")
          end
          source.game_match_reviews.update_all(resolved_game_id: owner.id)
          [source.name, *source.game_aliases.pluck(:name)].each { |name| add_alias(owner, name) }
          GameMatchReview.where("candidates @> ?::jsonb OR candidates @> ?::jsonb",
            [{ game_id: source.id }].to_json, [{ game_id: source.id.to_s }].to_json).find_each do |review|
            candidates = review.candidates.map do |candidate|
              candidate["game_id"].to_s == source.id.to_s ? candidate.merge("game_id" => owner.id, "name" => steam_name) : candidate
            end
            review.update!(candidates: candidates.uniq { |candidate| candidate["game_id"].to_s })
          end
          source.destroy!
        end
        add_alias(owner, owner.name) if owner.name != steam_name
        owner.update!(name: steam_name) if owner.name != steam_name
        profile
      end
    end

    private

    attr_reader :game, :profile, :steam_name

    def add_alias(owner, name)
      normalized = GameAlias.normalize(name)
      return if normalized.blank? || normalized == GameAlias.normalize(steam_name)

      owner.game_aliases.find_or_create_by!(normalized_name: normalized) { |record| record.name = name }
    end
  end
end
