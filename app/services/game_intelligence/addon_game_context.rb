module GameIntelligence
  class AddonGameContext
    ADDON = /\b(?:expansion|expansion pack|DLC|add[- ]on|downloadable content)\b/i

    def initialize(title:, preview: nil)
      @title = title.to_s
      @text = [title, preview].compact.join("\n")
    end

    def addon?
      @title.match?(ADDON) || (@title.match?(/\b(?:for|to)\b/i) && @text.match?(ADDON))
    end

    def parent_game
      return unless addon?

      text = GameAlias.normalize(@text)
      prefix = GameAlias.normalize(@title.split(":", 2).first) if @title.include?(":")
      matches = []
      Game.includes(:game_aliases).find_each do |game|
        [game.name, *game.game_aliases.map(&:name)].each do |name|
          normalized = GameAlias.normalize(name)
          next if normalized.blank?

          explicit = " #{text} ".match?(/ (?:expansion(?: pack)?|dlc|add on|downloadable content) (?:for|to|of) #{Regexp.escape(normalized)} /)
          colon = prefix == normalized
          before_addon = " #{text} ".match?(/ #{Regexp.escape(normalized)} (?:s )?(?:new )?(?:expansion|dlc|add on) /)
          priority = explicit ? 4 : (colon ? 3 : (before_addon ? 2 : 0))
          matches << [game, priority, normalized.length] if priority.positive?
        end
      end
      best = matches.map { |_, priority, length| [priority, length] }.max
      winners = matches.select { |_, priority, length| [priority, length] == best }.map(&:first).uniq
      winners.first if winners.one?
    end

    def addon_name?(name)
      leading = @title[/\A[“"«]?(.+?)[”"»]?\s+is\s+(?:an?|the)\s+/i, 1]
      leading ||= @title[/\A[“"«]?(.+?)[”"»]?\s+(?:expansion|DLC|add[- ]on)\b/i, 1]
      candidates = [leading]
      if @title.include?(":")
        candidates << @title.split(":", 2).last.to_s[/\A\s*[“"«]?(.+?)[”"»]?\s+(?:expansion|DLC|add[- ]on)\b/i, 1]
      end
      candidates.compact.any? { |candidate| GameAlias.normalize(candidate) == GameAlias.normalize(name) }
    end
  end
end
