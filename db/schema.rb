# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_12_24_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "balance_ledger_entries", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "payment_transaction_id"
    t.integer "kind", null: false
    t.integer "amount_cents", null: false
    t.integer "balance_after_cents", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payment_transaction_id"], name: "index_balance_ledger_entries_on_payment_transaction_id"
    t.index ["user_id"], name: "index_balance_ledger_entries_on_user_id"
  end

  create_table "game_aliases", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.string "name", null: false
    t.string "normalized_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id", "normalized_name"], name: "index_game_aliases_on_game_id_and_normalized_name", unique: true
    t.index ["game_id"], name: "index_game_aliases_on_game_id"
    t.index ["normalized_name"], name: "index_game_aliases_on_normalized_name"
  end

  create_table "game_collection_runs", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "game_source_profile_id", null: false
    t.string "collector", null: false
    t.string "status", default: "pending", null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_source_profile_id"], name: "index_game_collection_runs_on_game_source_profile_id"
    t.index ["news_article_id", "game_source_profile_id", "collector"], name: "idx_game_collection_runs_trigger", unique: true
    t.index ["news_article_id"], name: "index_game_collection_runs_on_news_article_id"
  end

  create_table "game_daily_collection_runs", force: :cascade do |t|
    t.bigint "game_source_profile_id", null: false
    t.date "collection_date", null: false
    t.string "collector", null: false
    t.string "status", default: "pending", null: false
    t.text "error"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_source_profile_id", "collection_date", "collector"], name: "index_game_daily_runs_on_profile_date_collector", unique: true
    t.index ["game_source_profile_id"], name: "index_game_daily_collection_runs_on_game_source_profile_id"
  end

  create_table "game_data_sources", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.jsonb "config", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_game_data_sources_on_key", unique: true
  end

  create_table "game_events", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "game_source_profile_id"
    t.string "kind", null: false
    t.string "external_id"
    t.datetime "occurred_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id", "occurred_at"], name: "index_game_events_on_game_id_and_occurred_at"
    t.index ["game_id"], name: "index_game_events_on_game_id"
    t.index ["game_source_profile_id", "external_id"], name: "idx_game_events_profile_external", unique: true, where: "((game_source_profile_id IS NOT NULL) AND (external_id IS NOT NULL))"
    t.index ["game_source_profile_id"], name: "index_game_events_on_game_source_profile_id"
  end

  create_table "game_match_reviews", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "resolved_game_id"
    t.string "status", default: "pending", null: false
    t.jsonb "candidates", default: [], null: false
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "recognition_requested_at"
    t.datetime "recognition_started_at"
    t.datetime "recognition_finished_at"
    t.text "recognition_error"
    t.index ["news_article_id"], name: "index_game_match_reviews_on_news_article_id", unique: true
    t.index ["resolved_game_id"], name: "index_game_match_reviews_on_resolved_game_id"
  end

  create_table "game_metric_definitions", force: :cascade do |t|
    t.string "key", null: false
    t.string "name", null: false
    t.string "unit", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_game_metric_definitions_on_key", unique: true
  end

  create_table "game_metric_observations", force: :cascade do |t|
    t.bigint "game_source_profile_id", null: false
    t.bigint "game_metric_definition_id", null: false
    t.decimal "value", precision: 24, scale: 8, null: false
    t.datetime "observed_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_metric_definition_id"], name: "index_game_metric_observations_on_game_metric_definition_id"
    t.index ["game_source_profile_id", "game_metric_definition_id", "observed_at"], name: "idx_game_observations_profile_metric_time", unique: true
  end

  create_table "game_review_excerpts", force: :cascade do |t|
    t.bigint "game_source_profile_id", null: false
    t.string "external_id", null: false
    t.text "excerpt", null: false
    t.boolean "positive", null: false
    t.string "language"
    t.string "source_url"
    t.datetime "reviewed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_source_profile_id", "external_id"], name: "idx_game_review_excerpts_external", unique: true
    t.index ["game_source_profile_id", "positive", "reviewed_at"], name: "idx_game_review_excerpts_recent"
    t.index ["game_source_profile_id"], name: "index_game_review_excerpts_on_game_source_profile_id"
  end

  create_table "game_snapshots", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.datetime "captured_at", null: false
    t.jsonb "metrics", default: {}, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id", "captured_at"], name: "index_game_snapshots_on_game_id_and_captured_at", unique: true
    t.index ["game_id"], name: "index_game_snapshots_on_game_id"
  end

  create_table "game_source_profiles", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "game_data_source_id", null: false
    t.string "external_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_data_source_id", "external_id"], name: "idx_game_profiles_source_external", unique: true
    t.index ["game_data_source_id"], name: "index_game_source_profiles_on_game_data_source_id"
    t.index ["game_id", "game_data_source_id"], name: "idx_game_profiles_game_source", unique: true
    t.index ["game_id"], name: "index_game_source_profiles_on_game_id"
  end

  create_table "game_steam_lookups", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.string "status", null: false
    t.jsonb "candidates", default: [], null: false
    t.text "error"
    t.datetime "searched_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_game_steam_lookups_on_game_id", unique: true
  end

  create_table "games", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "normalized_name"
    t.string "external_game_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_game_id"], name: "index_games_on_external_game_id"
    t.index ["normalized_name"], name: "index_games_on_normalized_name"
    t.index ["slug"], name: "index_games_on_slug", unique: true
  end

  create_table "news_article_games", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "game_id"
    t.string "request_id", null: false
    t.string "identified_game_name", null: false
    t.string "slug"
    t.decimal "confidence", precision: 5, scale: 4
    t.string "model"
    t.string "external_game_id"
    t.jsonb "raw_response", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_news_article_games_on_game_id"
    t.index ["news_article_id"], name: "index_news_article_games_on_news_article_id", unique: true
    t.index ["request_id"], name: "index_news_article_games_on_request_id"
    t.index ["slug"], name: "index_news_article_games_on_slug"
  end

  create_table "news_article_reads", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "user_id"
    t.uuid "visitor_uuid"
    t.datetime "read_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["news_article_id", "user_id"], name: "index_news_article_reads_on_news_article_id_and_user_id", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["news_article_id", "visitor_uuid"], name: "index_news_article_reads_on_news_article_id_and_visitor_uuid", unique: true, where: "(visitor_uuid IS NOT NULL)"
    t.index ["news_article_id"], name: "index_news_article_reads_on_news_article_id"
    t.index ["user_id", "read_at"], name: "index_news_article_reads_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_news_article_reads_on_user_id"
    t.index ["visitor_uuid", "read_at"], name: "index_news_article_reads_on_visitor_uuid_and_read_at"
  end

  create_table "news_article_tags", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "news_tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["news_article_id", "news_tag_id"], name: "index_news_article_tags_on_news_article_id_and_news_tag_id", unique: true
    t.index ["news_article_id"], name: "index_news_article_tags_on_news_article_id"
    t.index ["news_tag_id"], name: "index_news_article_tags_on_news_tag_id"
  end

  create_table "news_articles", force: :cascade do |t|
    t.bigint "news_source_id", null: false
    t.bigint "news_section_id", null: false
    t.string "source_article_id"
    t.string "canonical_url", null: false
    t.string "title"
    t.text "preview_text"
    t.text "body_text"
    t.string "image_url"
    t.datetime "published_at"
    t.datetime "fetched_at", null: false
    t.string "content_hash", null: false
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "body_html", default: "", null: false
    t.text "source_title"
    t.text "source_preview_text"
    t.text "source_body_text"
    t.datetime "translated_at"
    t.string "translation_model"
    t.string "translation_target_locale", default: "ru", null: false
    t.string "translation_source_locale", default: "en", null: false
    t.text "preview_html", default: "", null: false
    t.string "translation_status", default: "pending", null: false
    t.text "translation_error"
    t.datetime "translation_completed_at"
    t.datetime "translation_started_at"
    t.string "translation_request_id"
    t.integer "translation_attempts", default: 0, null: false
    t.bigint "news_crawl_run_id"
    t.boolean "full_article_available", default: false, null: false
    t.index ["canonical_url"], name: "index_news_articles_on_canonical_url"
    t.index ["full_article_available"], name: "index_news_articles_on_full_article_available"
    t.index ["news_crawl_run_id"], name: "index_news_articles_on_news_crawl_run_id"
    t.index ["news_section_id"], name: "index_news_articles_on_news_section_id"
    t.index ["news_source_id", "content_hash"], name: "index_news_articles_on_news_source_id_and_content_hash", unique: true
    t.index ["news_source_id", "source_article_id"], name: "index_news_articles_on_news_source_id_and_source_article_id", unique: true, where: "(source_article_id IS NOT NULL)"
    t.index ["news_source_id"], name: "index_news_articles_on_news_source_id"
    t.index ["published_at"], name: "index_news_articles_on_published_at"
    t.index ["translation_request_id"], name: "index_news_articles_on_translation_request_id"
    t.index ["translation_status", "created_at"], name: "index_news_articles_on_translation_status_and_created_at"
    t.index ["translation_status", "translation_started_at"], name: "idx_on_translation_status_translation_started_at_76d70d1b51"
  end

  create_table "news_crawl_runs", force: :cascade do |t|
    t.bigint "news_source_id", null: false
    t.bigint "news_section_id"
    t.integer "status", default: 0, null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.integer "pages_visited", default: 0, null: false
    t.integer "articles_found", default: 0, null: false
    t.integer "articles_saved", default: 0, null: false
    t.integer "articles_skipped", default: 0, null: false
    t.jsonb "crawl_errors", default: [], null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["news_section_id"], name: "index_news_crawl_runs_on_news_section_id"
    t.index ["news_source_id", "status"], name: "index_news_crawl_runs_on_news_source_id_and_status"
    t.index ["news_source_id"], name: "index_news_crawl_runs_on_news_source_id"
    t.index ["started_at"], name: "index_news_crawl_runs_on_started_at"
  end

  create_table "news_game_bookmarks", force: :cascade do |t|
    t.bigint "game_id", null: false
    t.bigint "user_id"
    t.uuid "visitor_uuid"
    t.datetime "bookmarked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id", "user_id"], name: "index_news_game_bookmarks_on_game_id_and_user_id", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["game_id", "visitor_uuid"], name: "index_news_game_bookmarks_on_game_id_and_visitor_uuid", unique: true, where: "(visitor_uuid IS NOT NULL)"
    t.index ["game_id"], name: "index_news_game_bookmarks_on_game_id"
    t.index ["user_id", "bookmarked_at"], name: "index_news_game_bookmarks_on_user_id_and_bookmarked_at"
    t.index ["visitor_uuid", "bookmarked_at"], name: "index_news_game_bookmarks_on_visitor_uuid_and_bookmarked_at"
  end

  create_table "news_game_snapshots", force: :cascade do |t|
    t.bigint "news_article_id", null: false
    t.bigint "game_snapshot_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_snapshot_id"], name: "index_news_game_snapshots_on_game_snapshot_id"
    t.index ["news_article_id"], name: "index_news_game_snapshots_on_news_article_id", unique: true
  end

  create_table "news_sections", force: :cascade do |t|
    t.bigint "news_source_id", null: false
    t.string "name", null: false
    t.string "url", null: false
    t.boolean "active", default: true, null: false
    t.jsonb "config", default: {}, null: false
    t.datetime "last_crawled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["news_source_id", "name"], name: "index_news_sections_on_news_source_id_and_name", unique: true
    t.index ["news_source_id"], name: "index_news_sections_on_news_source_id"
  end

  create_table "news_sources", force: :cascade do |t|
    t.string "name", null: false
    t.string "base_url", null: false
    t.boolean "active", default: true, null: false
    t.integer "crawl_delay_min_seconds", default: 1, null: false
    t.integer "crawl_delay_max_seconds", default: 3, null: false
    t.jsonb "config", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_news_sources_on_name", unique: true
  end

  create_table "news_tags", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_news_tags_on_name"
    t.index ["slug"], name: "index_news_tags_on_slug", unique: true
  end

  create_table "payment_transactions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", default: "yoomoney", null: false
    t.string "payment_method", default: "bank_card", null: false
    t.string "label", null: false
    t.integer "status", default: 0, null: false
    t.integer "requested_amount_cents", null: false
    t.integer "credited_amount_cents", default: 0, null: false
    t.integer "provider_net_amount_cents", default: 0, null: false
    t.string "provider_operation_id"
    t.datetime "paid_at"
    t.jsonb "provider_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["label"], name: "index_payment_transactions_on_label", unique: true
    t.index ["provider_operation_id"], name: "index_payment_transactions_on_provider_operation_id"
    t.index ["user_id"], name: "index_payment_transactions_on_user_id"
  end

  create_table "shard_bot_chat_messages", force: :cascade do |t|
    t.bigint "shard_id", null: false
    t.bigint "user_id", null: false
    t.text "content", null: false
    t.datetime "planned_at", null: false
    t.datetime "sent_at"
    t.integer "status", default: 0, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shard_id", "planned_at"], name: "index_shard_bot_chat_messages_on_shard_id_and_planned_at"
    t.index ["shard_id"], name: "index_shard_bot_chat_messages_on_shard_id"
    t.index ["status", "planned_at"], name: "index_shard_bot_chat_messages_on_status_and_planned_at"
    t.index ["user_id", "planned_at"], name: "index_shard_bot_chat_messages_on_user_id_and_planned_at"
    t.index ["user_id"], name: "index_shard_bot_chat_messages_on_user_id"
  end

  create_table "shard_chat_messages", force: :cascade do |t|
    t.bigint "shard_id", null: false
    t.bigint "user_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shard_id", "created_at"], name: "index_shard_chat_messages_on_shard_and_created_at"
    t.index ["shard_id"], name: "index_shard_chat_messages_on_shard_id"
    t.index ["user_id"], name: "index_shard_chat_messages_on_user_id"
  end

  create_table "shard_layer_memberships", force: :cascade do |t|
    t.bigint "shard_id", null: false
    t.bigint "shard_layer_id", null: false
    t.bigint "user_id", null: false
    t.datetime "joined_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_seen_at"], name: "index_shard_layer_memberships_on_last_seen_at"
    t.index ["shard_id", "user_id"], name: "index_shard_layer_memberships_on_shard_id_and_user_id", unique: true
    t.index ["shard_id"], name: "index_shard_layer_memberships_on_shard_id"
    t.index ["shard_layer_id", "user_id"], name: "index_shard_layer_memberships_on_shard_layer_id_and_user_id", unique: true
    t.index ["shard_layer_id"], name: "index_shard_layer_memberships_on_shard_layer_id"
    t.index ["user_id"], name: "index_shard_layer_memberships_on_user_id"
  end

  create_table "shard_layers", force: :cascade do |t|
    t.bigint "shard_id", null: false
    t.integer "layer_index", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "campaign_started_at"
    t.integer "campaign_target_players", default: 2, null: false
    t.jsonb "world_state", default: {}, null: false
    t.integer "world_state_version", default: 0, null: false
    t.datetime "world_state_simulated_at"
    t.index ["shard_id", "layer_index"], name: "index_shard_layers_on_shard_id_and_layer_index", unique: true
    t.index ["shard_id"], name: "index_shard_layers_on_shard_id"
    t.index ["status"], name: "index_shard_layers_on_status"
  end

  create_table "shards", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "game_id", null: false
    t.string "name", null: false
    t.string "world_seed", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_id"], name: "index_shards_on_game_id_unique", unique: true
    t.index ["status"], name: "index_shards_on_status"
    t.index ["user_id"], name: "index_shards_on_user_id"
  end

  create_table "tariffs", force: :cascade do |t|
    t.string "name", null: false
    t.integer "monthly_price_cents", default: 0, null: false
    t.integer "hourly_rate_cents", default: 0, null: false
    t.integer "billing_period_days", default: 30, null: false
    t.boolean "active", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tariffs_on_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.integer "role", default: 2, null: false
    t.integer "balance_cents", default: 0, null: false
    t.integer "hourly_rate_cents", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.string "external_id"
    t.jsonb "import_metadata", default: {}, null: false
    t.datetime "last_hourly_charge_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "tariff_id"
    t.string "prime_time_zone", default: "UTC", null: false
    t.integer "prime_slots_utc", default: [], null: false, array: true
    t.string "nickname", null: false
    t.boolean "nickname_change_used", default: false, null: false
    t.integer "world_level", default: 1, null: false
    t.bigint "world_xp_total", default: 0, null: false
    t.bigint "world_xp_bank", default: 0, null: false
    t.integer "world_boss_kills", default: 0, null: false
    t.integer "prime_cycle_days", default: 7, null: false
    t.integer "prime_cycle_slots_local", default: [], null: false, array: true
    t.date "prime_cycle_anchor_on", default: "2026-01-05", null: false
    t.uuid "guest_uuid"
    t.string "gameplay_role", default: "", null: false
    t.text "gameplay_goals", default: "", null: false
    t.boolean "show_in_prime_search", default: true, null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["external_id"], name: "index_users_on_external_id"
    t.index ["guest_uuid"], name: "index_users_on_guest_uuid", unique: true
    t.index ["nickname"], name: "index_users_on_nickname", unique: true
    t.index ["prime_cycle_slots_local"], name: "index_users_on_prime_cycle_slots_local", using: :gin
    t.index ["prime_slots_utc"], name: "index_users_on_prime_slots_utc", using: :gin
    t.index ["show_in_prime_search"], name: "index_users_on_show_in_prime_search"
    t.index ["tariff_id"], name: "index_users_on_tariff_id"
  end

  add_foreign_key "balance_ledger_entries", "payment_transactions", on_delete: :cascade
  add_foreign_key "balance_ledger_entries", "users", on_delete: :cascade
  add_foreign_key "game_aliases", "games", on_delete: :cascade
  add_foreign_key "game_collection_runs", "game_source_profiles", on_delete: :cascade
  add_foreign_key "game_collection_runs", "news_articles", on_delete: :cascade
  add_foreign_key "game_daily_collection_runs", "game_source_profiles", on_delete: :cascade
  add_foreign_key "game_events", "game_source_profiles"
  add_foreign_key "game_events", "games"
  add_foreign_key "game_match_reviews", "games", column: "resolved_game_id"
  add_foreign_key "game_match_reviews", "news_articles", on_delete: :cascade
  add_foreign_key "game_metric_observations", "game_metric_definitions"
  add_foreign_key "game_metric_observations", "game_source_profiles"
  add_foreign_key "game_review_excerpts", "game_source_profiles", on_delete: :cascade
  add_foreign_key "game_snapshots", "games"
  add_foreign_key "game_source_profiles", "game_data_sources"
  add_foreign_key "game_source_profiles", "games"
  add_foreign_key "game_steam_lookups", "games", on_delete: :cascade
  add_foreign_key "news_article_games", "games"
  add_foreign_key "news_article_games", "news_articles"
  add_foreign_key "news_article_reads", "news_articles"
  add_foreign_key "news_article_reads", "users", on_delete: :cascade
  add_foreign_key "news_article_tags", "news_articles"
  add_foreign_key "news_article_tags", "news_tags"
  add_foreign_key "news_articles", "news_crawl_runs"
  add_foreign_key "news_articles", "news_sections"
  add_foreign_key "news_articles", "news_sources"
  add_foreign_key "news_crawl_runs", "news_sections"
  add_foreign_key "news_crawl_runs", "news_sources"
  add_foreign_key "news_game_bookmarks", "games"
  add_foreign_key "news_game_bookmarks", "users", on_delete: :cascade
  add_foreign_key "news_game_snapshots", "game_snapshots"
  add_foreign_key "news_game_snapshots", "news_articles"
  add_foreign_key "news_sections", "news_sources"
  add_foreign_key "payment_transactions", "users", on_delete: :cascade
  add_foreign_key "shard_bot_chat_messages", "shards"
  add_foreign_key "shard_bot_chat_messages", "users"
  add_foreign_key "shard_chat_messages", "shards"
  add_foreign_key "shard_chat_messages", "users"
  add_foreign_key "shard_layer_memberships", "shard_layers"
  add_foreign_key "shard_layer_memberships", "shards"
  add_foreign_key "shard_layer_memberships", "users"
  add_foreign_key "shard_layers", "shards"
  add_foreign_key "shards", "games"
  add_foreign_key "shards", "users", on_delete: :cascade
  add_foreign_key "users", "tariffs"
end
