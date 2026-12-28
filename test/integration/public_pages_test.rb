require "test_helper"
require "nokogiri"

class PublicPagesTest < ActionDispatch::IntegrationTest
  setup do
    host! "farmspot.test"
    source = NewsSource.create!(name: "Example", base_url: "https://example.com", active: true, config: {})
    section = source.news_sections.create!(name: "Main", url: "https://example.com/news", active: true, config: {})
    @article = section.news_articles.create!(
      news_source: source, canonical_url: "https://example.com/1", title: "Игровые новости",
      preview_text: "Описание новости", body_text: "Текст новости", content_hash: "public-page-1",
      fetched_at: Time.current, translated_at: Time.current, translation_status: "translated"
    )
    @pending = section.news_articles.create!(
      news_source: source, canonical_url: "https://example.com/2", title: "Черновик",
      content_hash: "public-page-2", fetched_at: Time.current, translation_status: "pending"
    )
  end

  test "article has server rendered content and canonical metadata" do
    get "/news/#{@article.id}", params: { source_id: 1 }
    assert_response :success
    doc = Nokogiri::HTML(response.body)
    assert_equal ["Игровые новости"], doc.css("h1").map(&:text)
    assert_equal "http://farmspot.test/news/#{@article.id}", doc.at_css('link[rel="canonical"]')["href"]
    assert_equal "Описание новости", doc.at_css('meta[name="description"]')["content"]
    assert_includes doc.at_css('script[type="application/ld+json"]').text, "NewsArticle"
    assert_includes doc.text, "Текст новости"
  end

  test "feed links to published articles" do
    get "/news"
    assert_response :success
    assert_select "h1", "Новости"
    assert_select "a[href=?]", "/news/#{@article.id}"
    assert_select "a[href=?]", "/news/#{@pending.id}", count: 0
  end

  test "missing and unpublished articles return 404" do
    get "/news/#{@pending.id}"
    assert_response :not_found
    get "/news/999999999"
    assert_response :not_found
    get "/games/999999999"
    assert_response :not_found
  end

  test "game pages remain available with noindex" do
    game = Game.create!(name: "Example game", slug: "example-game")
    get "/games/#{game.id}"
    assert_response :success
    assert_select 'meta[name="robots"][content="noindex, follow"]'
    assert_select 'link[rel="canonical"][href=?]', "http://farmspot.test/games/#{game.id}"
    get "/news/#{@article.id}"
    assert_select 'meta[name="robots"][content="index, follow"]'
  end
end
