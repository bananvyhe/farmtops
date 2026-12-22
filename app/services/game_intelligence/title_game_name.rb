module GameIntelligence
  class TitleGameName
    DESCRIPTOR = /\A[“"«]?(?<name>[\p{Lu}\p{N}][\p{L}\p{N}’' -]{1,70}?)[”"»]?\s+is\s+(?:an?|the)\s+[^.!?\n]{0,80}\b(?:game|brawler|shooter|platformer|RPG|MMORPG|MMO|simulator)\b/u

    def self.call(title)
      name = title.to_s.match(DESCRIPTOR)&.[](:name)&.strip
      return if !name || name.empty? || name.split.size > 8
      return unless name.split.all? { |word| word.match?(/\A[\p{Lu}\p{N}]/u) || %w[of the and].include?(word) }
      return if %w[This That It There].include?(name.split.first)

      name
    end
  end
end
