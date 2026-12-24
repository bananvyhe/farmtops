module GameIntelligence
  class DailySteamProfilesJob
    include Sidekiq::Job

    def perform(date = nil, after_id = 0)
      date ||= Time.current.utc.to_date.iso8601
      return unless date == Time.current.utc.to_date.iso8601

      source = GameDataSource.find_by(key: "steam")
      return unless source && source.config["enabled"] == true

      ids = GameSourceProfile.where(game_data_source: source).where("id > ?", after_id)
        .order(:id).limit(50).pluck(:id)
      ids.each_with_index do |id, index|
        %w[steam_current_players steam_reviews].each_with_index do |collector, offset|
          DailySteamCollectionJob.perform_in((index * 10 + offset * 5).seconds, id, date, collector)
        end
      end
      self.class.perform_in(500.seconds, date, ids.last) if ids.size == 50
    end
  end
end
