module GameIntelligence
  class NumberedGameTitle
    def initialize(title:)
      @title = GameAlias.normalize(title)
    end

    def resolve
      matches = []
      catalog = []
      non_game_names = NonGameNames.new
      Game.includes(:game_aliases).find_each do |game|
        next if non_game_names.include?(game.name)

        [game.name, *game.game_aliases.map(&:name)].each do |name|
          next if non_game_names.include?(name)

          base = GameAlias.normalize(name)
          next if base.blank?
          catalog << [base, game]

          match = /(?:\A| )#{Regexp.escape(base)} ([2-9]|[1-9]\d|x{1,2}|x(?:ix|iv|v?i{1,3})|viii|vii|vi|iii|ii|iv|v|ix)(?= |\z)/.match(@title)
          next if match && @title[match.end(0)..].to_s.match?(/\A (?:million|billion|players|users|percent|years|months|млн|миллион\p{L}*|игрок\p{L}*|процент\p{L}*|лет|год\p{L}*|месяц\p{L}*)(?: |\z)/)

          matches << [match.begin(0), -base.length, game, match[1]] if match
        end
      end
      match = matches.min_by { |position, length, _, _| [position, length] }
      return unless match

      _, _, base_game, number = match
      name = "#{base_game.name} #{number.match?(/\A[a-z]+\z/) ? number.upcase : number}"
      normalized = GameAlias.normalize(name)
      existing = catalog.select do |entry, _|
        (entry == normalized || entry.start_with?("#{normalized} ")) && " #{@title} ".include?(" #{entry} ")
      end.max_by { |entry, _| entry.length }&.last
      existing || Game.find_or_match_by_identified_name!(identified_game_name: name, slug: name.parameterize)
    end
  end
end
