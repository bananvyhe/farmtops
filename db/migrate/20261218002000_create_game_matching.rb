class CreateGameMatching < ActiveRecord::Migration[8.0]
  def change
    create_table :game_aliases do |t|
      t.references :game, null: false, foreign_key: { on_delete: :cascade }
      t.string :name, null: false
      t.string :normalized_name, null: false
      t.timestamps
    end
    add_index :game_aliases, [:game_id, :normalized_name], unique: true
    add_index :game_aliases, :normalized_name

    create_table :game_match_reviews do |t|
      t.references :news_article, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :resolved_game, foreign_key: { to_table: :games }
      t.string :status, null: false, default: "pending"
      t.jsonb :candidates, null: false, default: []
      t.datetime :reviewed_at
      t.timestamps
    end
  end
end
