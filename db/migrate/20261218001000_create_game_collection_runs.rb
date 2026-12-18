class CreateGameCollectionRuns < ActiveRecord::Migration[8.0]
  def change
    create_table :game_collection_runs do |t|
      t.references :news_article, null: false, foreign_key: { on_delete: :cascade }
      t.references :game_source_profile, null: false, foreign_key: { on_delete: :cascade }
      t.string :collector, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :started_at
      t.datetime :finished_at
      t.text :error
      t.timestamps
    end
    add_index :game_collection_runs, [:news_article_id, :game_source_profile_id, :collector],
      unique: true, name: "idx_game_collection_runs_trigger"
  end
end
