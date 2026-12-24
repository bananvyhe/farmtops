module GameIntelligence
  class DailySteamCollectionJob
    include Sidekiq::Job

    COLLECTORS = %w[steam_current_players steam_reviews].freeze

    def perform(profile_id, date, collector)
      return unless COLLECTORS.include?(collector) && date == Time.current.utc.to_date.iso8601

      profile = GameSourceProfile.find_by(id: profile_id)
      return unless profile && profile.game_data_source.key == "steam" && profile.game_data_source.config["enabled"] == true

      run = GameDailyCollectionRun.find_or_create_by!(game_source_profile: profile, collection_date: date, collector: collector)
      claimed = run.with_lock do
        next false if run.succeeded? || run.skipped? || (run.running? && run.started_at && run.started_at > 15.minutes.ago)

        run.update!(status: :running, started_at: Time.current, finished_at: nil, error: nil)
        true
      end
      return unless claimed

      result = Collectors.build(collector).call(profile)
      run.with_lock do
        PersistResult.new(profile: profile, result: result, observed_at: Time.current).call
        run.update!(status: :succeeded, finished_at: Time.current)
      end
    rescue Collectors::PermanentError => e
      run&.update!(status: :skipped, finished_at: Time.current, error: e.message.truncate(2000)) if claimed
    rescue StandardError => e
      run&.update!(status: :failed, finished_at: Time.current, error: "#{e.class}: #{e.message}".truncate(2000)) if claimed
      raise
    end
  end
end
