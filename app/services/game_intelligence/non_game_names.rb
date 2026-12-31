require "uri"
require "set"

module GameIntelligence
  class NonGameNames
    def initialize
      @source_abbreviations = {}
      names = NewsSource.pluck(:name, :base_url).flat_map do |name, url|
        host = URI.parse(url.to_s).host.to_s.sub(/\Awww\./i, "") rescue ""
        parts = name.to_s.gsub(/([a-z])([A-Z])/, '\\1 \\2').split
        short = nil
        if parts.size > 1 && parts.last.match?(/\A[A-Z]{1,3}\z/)
          short = parts[0...-1].join(" ")
          @source_abbreviations[GameAlias.normalize(short)] = parts.last.downcase
        end
        [name, short, host, host.split(".").first]
      end
      GameSourceProfile.where("metadata ? 'store_details'").find_each do |profile|
        details = profile.metadata.to_h.fetch("store_details", {}).to_h
        names.concat(Array(details["developers"]))
        names.concat(Array(details["publishers"]))
      end
      @names = names.map { |name| GameAlias.normalize(name) }.reject(&:blank?).to_set
    end

    def include?(name)
      normalized = GameAlias.normalize(name)
      return false if normalized.blank?
      return true if @names.include?(normalized)

      # Some source names are abbreviated in their domain or display name.
      words = normalized.split
      return false if words.size < 2 || words.first.length < 5

      suffix = @source_abbreviations[words.first]
      return true if suffix && words[1].start_with?(suffix[0])

      abbreviation = words.drop(1).map { |word| word[0] }.join
      shortened = words.drop(1).map { |word| word[0, 2] }.join
      @names.include?("#{words.first}#{abbreviation}") || @names.include?("#{words.first}#{shortened}")
    end
  end
end
