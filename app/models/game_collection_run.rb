class GameCollectionRun < ApplicationRecord
  belongs_to :news_article
  belongs_to :game_source_profile

  enum :status, { pending: "pending", running: "running", succeeded: "succeeded", failed: "failed", skipped: "skipped" }, validate: true
  validates :collector, presence: true, uniqueness: { scope: [:news_article_id, :game_source_profile_id] }

  def legacy_unavailable_players?
    failed? && collector == "steam_current_players" && error.to_s.match?(/\bHTTP (404|410)\b/)
  end

  def mark_players_unavailable!
    return unless legacy_unavailable_players?

    update!(status: :skipped, error: players_unavailable_message, finished_at: finished_at || Time.current)
  end

  def players_unavailable_message
    code = error.to_s[/\bHTTP (404|410)\b/, 1]
    "Steam не предоставляет число игроков (HTTP #{code})"
  end
end
