class CreateGameIntelligence < ActiveRecord::Migration[8.0]
  def change
    create_table :game_data_sources do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.jsonb :config, null: false, default: {}
      t.timestamps
    end
    add_index :game_data_sources, :key, unique: true

    create_table :game_source_profiles do |t|
      t.references :game, null: false, foreign_key: true
      t.references :game_data_source, null: false, foreign_key: true
      t.string :external_id, null: false
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :game_source_profiles, [:game_id, :game_data_source_id], unique: true,
      name: "idx_game_profiles_game_source"
    add_index :game_source_profiles, [:game_data_source_id, :external_id], unique: true,
      name: "idx_game_profiles_source_external"

    create_table :game_metric_definitions do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.string :unit, null: false
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :game_metric_definitions, :key, unique: true

    create_table :game_metric_observations do |t|
      t.references :game_source_profile, null: false, foreign_key: true, index: false
      t.references :game_metric_definition, null: false, foreign_key: true
      t.decimal :value, precision: 24, scale: 8, null: false
      t.datetime :observed_at, null: false
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :game_metric_observations, [:game_source_profile_id, :game_metric_definition_id, :observed_at],
      unique: true, name: "idx_game_observations_profile_metric_time"

    create_table :game_events do |t|
      t.references :game, null: false, foreign_key: true
      t.references :game_source_profile, foreign_key: true
      t.string :kind, null: false
      t.string :external_id
      t.datetime :occurred_at, null: false
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :game_events, [:game_id, :occurred_at]
    add_index :game_events, [:game_source_profile_id, :external_id], unique: true,
      where: "game_source_profile_id IS NOT NULL AND external_id IS NOT NULL",
      name: "idx_game_events_profile_external"

    create_table :game_snapshots do |t|
      t.references :game, null: false, foreign_key: true
      t.datetime :captured_at, null: false
      t.jsonb :metrics, null: false, default: {}
      t.jsonb :metadata, null: false, default: {}
      t.timestamps
    end
    add_index :game_snapshots, [:game_id, :captured_at], unique: true

    create_table :news_game_snapshots do |t|
      t.references :news_article, null: false, foreign_key: true, index: { unique: true }
      t.references :game_snapshot, null: false, foreign_key: true
      t.timestamps
    end
  end
end
