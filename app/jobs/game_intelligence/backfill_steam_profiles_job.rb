module GameIntelligence
  class BackfillSteamProfilesJob
    include Sidekiq::Job

    BATCH_SIZE = 50
    INTERVAL = 5.seconds

    def perform(after_id = 0)
      source = GameDataSource.find_by(key: "steam")
      return unless source && source.config["enabled"] == true

      ids = Game.where(id: NewsArticleGame.where.not(game_id: nil).select(:game_id))
        .where("games.id > ?", after_id).order(:id).limit(BATCH_SIZE).pluck(:id)

      ids.each_with_index do |id, index|
        ResolveSteamProfileJob.perform_in(index * INTERVAL, id)
      end
      self.class.perform_in(BATCH_SIZE * INTERVAL, ids.last) if ids.size == BATCH_SIZE
    end
  end
end
