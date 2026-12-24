module GameIntelligence
  class RecheckSteamCandidatesJob
    include Sidekiq::Job

    def perform
      source = GameDataSource.find_by(key: "steam")
      return unless source && source.config["enabled"] == true

      GameSteamLookup.pending.order(:id).limit(50).each_with_index do |lookup, index|
        ResolveSteamProfileJob.perform_in(index * 5.seconds, lookup.game_id)
      end
    end
  end
end
