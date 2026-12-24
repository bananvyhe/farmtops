namespace :game_intelligence do
  desc "Queue Steam lookup and collection for news-linked games"
  task backfill_steam_profiles: :environment do
    jid = GameIntelligence::BackfillSteamProfilesJob.perform_async
    puts "Steam profile backfill queued: #{jid}"
  end
end
