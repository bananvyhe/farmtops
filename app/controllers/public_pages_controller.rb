class PublicPagesController < ActionController::Base
  layout false
  helper_method :site_origin, :page_url, :page_assets, :page_description, :structured_data, :social_image

  def news
    @title = "Новости"
    @description = "Свежие новости Farmspot и связанные игровые материалы."
    @articles = public_articles.where.not(news_source_id: NewsSource.general_feed_hidden_source_ids).recent.limit(24)
    render :page
  end

  def article
    @article = public_articles.find_by(id: params[:id])
    return head :not_found unless @article

    @title = @article.title.presence || "Новость"
    @description = page_description(@article.preview_text.presence || @article.body_text.presence || @title)
    @game = @article.news_article_game&.game
    @image = "#{site_origin}/api/news/#{@article.id}/image" if @article.image_url.present?
    render :page
  end

  def game
    @game = Game.find_by(id: params[:id])
    return head :not_found unless @game

    @noindex = true
    @title = @game.name
    @description = "Статистика и последние события игры #{@game.name} на Farmspot."
    @articles = public_articles.joins(:news_article_game).where(news_article_games: { game_id: @game.id }).recent.limit(24)
    render :page
  end

  private

  def public_articles
    NewsArticle.where(translation_status: "translated").where.not(translated_at: nil)
      .where.not(news_source_id: NewsSource.blocked_source_ids)
  end

  def site_origin
    Rails.env.production? ? "https://farmspot.ru" : request.base_url
  end

  def page_url
    "#{site_origin}#{request.path}"
  end

  def page_description(value)
    value.to_s.squish.truncate(180)
  end

  def social_image
    @image || "#{site_origin}/og-farmspot.png"
  end

  def page_assets
    path = Rails.root.join("seo-shell.html")
    return "" unless path.file?

    doc = Nokogiri::HTML5(File.read(path))
    doc.css('script[type="module"][src], link[rel="stylesheet"], link[rel="modulepreload"]').map(&:to_html).join("\n")
  end

  def structured_data
    data = { "@context" => "https://schema.org", "@type" => "WebSite", "name" => "Farmspot", "url" => "#{site_origin}/" }
    if @article
      data = {
        "@context" => "https://schema.org", "@type" => "NewsArticle",
        "headline" => @title, "description" => @description, "mainEntityOfPage" => page_url,
        "datePublished" => (@article.published_at || @article.fetched_at)&.iso8601,
        "dateModified" => @article.updated_at&.iso8601,
        "publisher" => { "@type" => "Organization", "name" => "Farmspot", "url" => site_origin },
        "image" => @image
      }.compact
    elsif @game
      data = { "@context" => "https://schema.org", "@type" => "WebPage", "name" => @title, "url" => page_url, "description" => @description }
    end
    data.to_json
  end
end
