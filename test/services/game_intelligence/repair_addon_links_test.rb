require "test_helper"
require "securerandom"

class GameIntelligenceRepairAddonLinksTest < ActiveSupport::TestCase
  test "previews and corrects an explicit expansion link" do
    key = SecureRandom.hex(8)
    parent = Game.create!(name: "World of Warcraft", slug: "wow-#{key}")
    addon = Game.create!(name: "Forever", slug: "forever-#{key}")
    source = NewsSource.create!(name: key, base_url: "https://example.com")
    section = source.news_sections.create!(name: "Main", url: "https://example.com/news")
    article = section.news_articles.create!(news_source: source, canonical_url: "https://example.com/#{key}",
      source_title: "Forever is an expansion for World of Warcraft", content_hash: key, fetched_at: Time.current)
    link = article.create_news_article_game!(game: addon, request_id: key, identified_game_name: addon.name)
    repair = GameIntelligence::RepairAddonLinks.new
    assert_equal [{ article_id: article.id, old_game_id: addon.id, parent_game_id: parent.id }], repair.call
    assert_equal addon.id, link.reload.game_id
    repair.call(apply: true)
    assert_equal parent.id, link.reload.game_id
  end
end
