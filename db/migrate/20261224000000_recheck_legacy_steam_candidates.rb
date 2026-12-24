class RecheckLegacySteamCandidates < ActiveRecord::Migration[8.0]
  def up
    execute "UPDATE game_steam_lookups SET status = 'pending' WHERE status = 'ambiguous'"
  end

  def down
    execute "UPDATE game_steam_lookups SET status = 'ambiguous' WHERE status = 'pending'"
  end
end
