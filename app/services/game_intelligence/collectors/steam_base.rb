require "json"
require "uri"

module GameIntelligence
  module Collectors
    class SteamBase
      def initialize(http: News::HttpClient.new)
        @http = http
      end

      private

      def app_id(profile)
        id = profile.external_id.to_s
        raise Error, "Invalid Steam app ID" unless id.match?(/\A[1-9]\d*\z/)

        id
      end

      def json(url, params)
        body = @http.fetch("#{url}?#{URI.encode_www_form(params)}")
        JSON.parse(body)
      rescue News::HttpClient::Error => e
        Collectors.raise_http_error(e)
      rescue JSON::ParserError => e
        raise Error, e.message
      end

      def count(value)
        raise Error, "Missing or invalid count" unless value.is_a?(Integer) && value >= 0

        value
      end
    end
  end
end
