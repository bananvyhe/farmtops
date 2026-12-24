class CreateGameDailyCollectionRuns < ActiveRecord::Migration[8.0]
  def change
    create_table :game_daily_collection_runs do |t|
      t.references :game_source_profile, null: false, foreign_key: { on_delete: :cascade }
      t.date :collection_date, null: false
      t.string :collector, null: false
      t.string :status, null: false, default: "pending"
      t.text :error
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :game_daily_collection_runs, [:game_source_profile_id, :collection_date, :collector],
      unique: true, name: "index_game_daily_runs_on_profile_date_collector"
  end
end
