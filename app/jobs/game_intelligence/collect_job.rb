module GameIntelligence
  class CollectJob
    include Sidekiq::Job

    def perform(article_id, profile_id, collector)
      profile = GameSourceProfile.find_by(id: profile_id)
      return unless profile && NewsArticleGame.exists?(news_article_id: article_id, game_id: profile.game_id)
      return unless profile.game_data_source.config["enabled"] == true
      return unless Collectors.for_source(profile.game_data_source.key).include?(collector)

      run = GameCollectionRun.find_or_create_by!(news_article_id: article_id, game_source_profile: profile, collector: collector)
      claimed = run.with_lock do
        if run.legacy_unavailable_players?
          run.mark_players_unavailable!
          next false
        end
        next false if run.succeeded? || run.skipped? || (run.running? && run.started_at && run.started_at > 15.minutes.ago) ||
          (run.failed? && run.error.to_s.start_with?("GameIntelligence::Collectors::PermanentError:"))

        run.update!(status: :running, started_at: Time.current, finished_at: nil, error: nil)
        true
      end
      return unless claimed

      result = Collectors.build(collector).call(profile)
      run.with_lock do
        PersistResult.new(profile: profile, result: result, observed_at: Time.current).call
        run.update!(status: :succeeded, finished_at: Time.current)
      end
    rescue Collectors::Unavailable => e
      run&.update!(status: :skipped, finished_at: Time.current, error: e.message) if claimed
    rescue Collectors::PermanentError => e
      run&.update!(status: :failed, finished_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)) if claimed
    rescue StandardError => e
      run&.update!(status: :failed, finished_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)) if claimed
      raise
    end
  end
end
