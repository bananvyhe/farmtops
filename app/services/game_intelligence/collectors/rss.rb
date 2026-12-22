require "nokogiri"
require "digest"
require "time"

module GameIntelligence
  module Collectors
    class Rss
      def initialize(http: News::HttpClient.new)
        @http = http
      end

      def call(profile)
        url = profile.metadata["feed_url"].to_s
        uri = URI.parse(url)
        raise Error, "RSS feed URL is missing or invalid" unless %w[http https].include?(uri.scheme) && uri.host.present?

        document = Nokogiri::XML(@http.fetch(url)) { |config| config.strict.nonet }
        entries = document.xpath("//*[local-name()='item' or local-name()='entry']")
        raise Error, "Unsupported feed format" unless document.root && %w[rss feed RDF].include?(document.root.name)

        events = entries.filter_map { |entry| event_for(entry) }
        Result.new(events: events)
      rescue News::HttpClient::Error => e
        Collectors.raise_http_error(e)
      rescue URI::InvalidURIError, Nokogiri::XML::SyntaxError => e
        raise Error, e.message
      end

      private

      def event_for(entry)
        title = entry.at_xpath("./*[local-name()='title']")&.text.to_s.strip
        date = entry.at_xpath("./*[local-name()='pubDate' or local-name()='published' or local-name()='updated' or local-name()='date']")&.text
        return if date.blank?

        occurred_at = Time.parse(date).utc
        link_node = entry.at_xpath("./*[local-name()='link' and (not(@rel) or @rel='alternate')]")
        link = link_node&.[]("href").presence || link_node&.text.to_s.strip
        id = entry.at_xpath("./*[local-name()='guid' or local-name()='id']")&.text.to_s.strip.presence ||
          link.presence || Digest::SHA256.hexdigest("#{title}|#{date}")
        { external_id: id, kind: "rss_entry", occurred_at: occurred_at, metadata: { "title" => title, "url" => link } }
      rescue ArgumentError
        nil
      end
    end
  end
end
