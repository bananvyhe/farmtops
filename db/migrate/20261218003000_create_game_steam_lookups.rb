class CreateGameSteamLookups < ActiveRecord::Migration[8.0]
  def change
    create_table :game_steam_lookups do |t|
      t.references :game, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :status, null: false
      t.jsonb :candidates, null: false, default: []
      t.text :error
      t.datetime :searched_at, null: false
      t.timestamps
    end
  end
end
