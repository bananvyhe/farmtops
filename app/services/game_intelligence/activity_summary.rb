module GameIntelligence
  class ActivitySummary
    UPDATE_TITLE = /\b(update|patch|hotfix|release|changelog|roadmap)\b|обновлен|обновлён|патч|релиз|дорожная карта/i

    def initialize(game:, now: Time.current)
      @game, @now = game, now
    end

    def call
      current = count_updates((@now - 7.days)..@now)
      previous = count_updates((@now - 14.days)...(@now - 7.days))
      {
        update_mentions_7d: current,
        previous_update_mentions_7d: previous,
        change: current && previous ? current - previous : nil,
        basis: "observed_titles"
      }
    end

    private

    def count_updates(window)
      runs = GameCollectionRun.joins(:game_source_profile)
        .where(game_source_profiles: { game_id: @game.id }, collector: %w[steam_news rss], status: "succeeded")
        .where(finished_at: window)
      return nil unless runs.exists?

      @game.game_events.where(occurred_at: window).count { |event| event.metadata["title"].to_s.match?(UPDATE_TITLE) }
    end
  end
end
