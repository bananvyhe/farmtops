require "digest"

namespace :game_intelligence do
  desc "Mark historical Steam player-count 404/410 runs as skipped"
  task normalize_unavailable_player_runs: :environment do
    count = 0
    GameCollectionRun.where(collector: "steam_current_players", status: "failed").find_each do |run|
      next unless run.legacy_unavailable_players?

      run.mark_players_unavailable!
      count += 1
    end
    puts "Marked skipped: #{count}"
  end

  desc "Inspect or cancel 404/410 retries for Game Intelligence (APPLY=1 cancels)"
  task inspect_retries: :environment do
    require "sidekiq/api"

    classes = %w[GameIntelligence::CollectJob GameIntelligence::DispatchJob]
    apply = ENV["APPLY"] == "1"
    counts = Hash.new(0)
    cancellations = []
    Sidekiq::RetrySet.new.each do |entry|
      next unless classes.include?(entry.klass)

      status = entry.item["error_message"].to_s[/\bHTTP (\d{3})\b/, 1]
      counts[[entry.klass, status || "other"]] += 1
      cancellations << entry if apply && %w[404 410].include?(status)
    end
    removed = cancellations.count { |entry| entry.delete }
    counts.sort.each { |(job, status), count| puts "#{job} HTTP #{status}: #{count}" }
    puts "#{apply ? 'Cancelled' : 'Dry run, cancelled'}: #{removed}"
  end

  desc "Queue legacy recognition for pending reviews without a confident local candidate"
  task recognize_pending: :environment do
    GameMatchReview.pending.where(recognition_requested_at: nil).find_each do |review|
      next if review.ambiguous?
      next if review.candidates.any? { |candidate| candidate["score"].to_f >= GameIntelligence::GameMatcher::AUTO_THRESHOLD }

      puts "Queued review #{review.id}" if review.request_recognition!
    end
  end

  desc "Create clearly labelled development-only articles and collect real Steam statistics"
  task seed_development: :environment do
    abort "This task runs only in development" unless Rails.env.development?

    games = ["Dota 2", "Counter-Strike 2", "Terraria"]
    records = games.index_with do |name|
      Game.find_or_match_by_identified_name!(identified_game_name: name, slug: name.parameterize)
    end

    source = NewsSource.find_or_create_by!(name: "LOCAL Game Intelligence test") do |record|
      record.base_url = "https://example.invalid/game-intelligence"
      record.active = false
    end
    section = source.news_sections.find_or_create_by!(name: "Development fixtures") do |record|
      record.url = "https://example.invalid/game-intelligence"
      record.active = false
    end

    games.each do |name|
      [1, 2].each do |edition|
        next if edition == 2 && !GameMetricObservation.joins(:game_source_profile)
          .where(game_source_profiles: { game_id: records.fetch(name).id }).exists?

        key = "gi-dev-#{name.parameterize}#{edition == 2 ? '-history' : ''}"
        article = section.news_articles.find_or_create_by!(source_article_id: key) do |record|
          record.news_source = source
          record.canonical_url = "https://example.invalid/game-intelligence/#{key}"
          record.content_hash = Digest::SHA256.hexdigest(key)
          label = edition == 2 ? "проверка исторического снимка" : "тестовая новость"
          record.title = "[DEV TEST] #{name} — #{label}"
          record.source_title = record.title
          record.preview_text = "Синтетическая статья для проверки привязки Game Intelligence."
          record.body_text = record.preview_text
          record.fetched_at = Time.current
          record.published_at = Time.current
          record.translation_status = :translated
        end
        GameIntelligence::GameMatcher.new(article: article).call
        game_id = article.reload.news_article_game&.game_id
        if game_id
          GameIntelligence::DispatchJob.perform_async(article.id, game_id)
          puts "#{name}: article #{article.id}, game #{game_id}, collection queued"
        else
          puts "#{name}: article #{article.id}, matching requires review"
        end
      end
    end
  end
end
