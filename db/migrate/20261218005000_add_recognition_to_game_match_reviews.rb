class AddRecognitionToGameMatchReviews < ActiveRecord::Migration[8.0]
  def change
    change_table :game_match_reviews, bulk: true do |t|
      t.datetime :recognition_requested_at
      t.datetime :recognition_started_at
      t.datetime :recognition_finished_at
      t.text :recognition_error
    end
  end
end
