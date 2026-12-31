module GameIntelligence
  class CompanyNewsContext
    COMPANY = /(?:\A|[^\p{L}\p{N}_])(?:company|companies|studio|studios|publisher|publishers|corporation|corp|компани\p{L}*|студи\p{L}*|издател\p{L}*|корпораци\p{L}*)(?=\z|[^\p{L}\p{N}_])/i
    CORPORATE_EVENT = /(?:\A|[^\p{L}\p{N}_])(?:layoffs?|laid off|lay off|acquir\w*|acquisition|merger|merges?|restructur\w*|bankrupt\w*|earnings|shares|stock|revenue|увольнен\p{L}*|сокращ[её]н\p{L}*|поглощ[её]н\p{L}*|банкрот\p{L}*|выручк\p{L}*|акци[яийю]\p{L}*|реструктуризац\p{L}*)(?=\z|[^\p{L}\p{N}_])/i
    GAME_SIGNAL = /(?:\A|[^\p{L}\p{N}_])(?:game|games|expansion|DLC|gameplay|MMO|RPG|игра|игры|игру|дополнение|геймплей)(?=\z|[^\p{L}\p{N}_])/i

    def self.call(title)
      text = title.to_s
      text.match?(CORPORATE_EVENT) && (text.match?(COMPANY) || !text.match?(GAME_SIGNAL))
    end
  end
end
