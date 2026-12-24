module GameIntelligence
  class RecheckSteamCandidatesJob
    include Sidekiq::Job

    def perform(after_id = 0)
      source = GameDataSource.find_by(key: "steam")
      return unless source && source.config["enabled"] == true

      lookups = GameSteamLookup.pending.where("id > ?", after_id).order(:id).limit(50).to_a
      lookups.each_with_index do |lookup, index|
        ResolveSteamProfileJob.perform_in(index * 5.seconds, lookup.game_id)
      end
      self.class.perform_in(250.seconds, lookups.last.id) if lookups.size == 50
    end
  end
end
