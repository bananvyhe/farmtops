class CreateGameReviewExcerpts < ActiveRecord::Migration[8.0]
  def change
    create_table :game_review_excerpts do |t|
      t.references :game_source_profile, null: false, foreign_key: { on_delete: :cascade }
      t.string :external_id, null: false
      t.text :excerpt, null: false
      t.boolean :positive, null: false
      t.string :language
      t.string :source_url
      t.datetime :reviewed_at, null: false
      t.timestamps
    end
    add_index :game_review_excerpts, [:game_source_profile_id, :external_id], unique: true,
      name: "idx_game_review_excerpts_external"
    add_index :game_review_excerpts, [:game_source_profile_id, :positive, :reviewed_at],
      name: "idx_game_review_excerpts_recent"
  end
end
