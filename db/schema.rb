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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "ai_reports", force: :cascade do |t|
    t.bigint "user_id"
    t.string "kind", null: false
    t.string "context"
    t.text "excerpt"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_ai_reports_on_created_at"
    t.index ["user_id"], name: "index_ai_reports_on_user_id"
  end

  create_table "ai_requests", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "user_id", null: false
    t.bigint "study_id", null: false
    t.string "kind", null: false
    t.string "status", default: "pending", null: false
    t.string "fingerprint"
    t.jsonb "params", default: {}, null: false
    t.jsonb "result"
    t.string "error"
    t.bigint "illustration_quota_id"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_ai_requests_on_created_at"
    t.index ["study_id"], name: "index_ai_requests_on_study_id"
    t.index ["token"], name: "index_ai_requests_on_token", unique: true
    t.index ["user_id", "fingerprint", "status"], name: "index_ai_requests_on_user_id_and_fingerprint_and_status"
    t.index ["user_id"], name: "index_ai_requests_on_user_id"
  end

  create_table "books", force: :cascade do |t|
    t.integer "chapter_count", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.string "osis_code", null: false
    t.integer "position", null: false
    t.integer "testament", null: false
    t.datetime "updated_at", null: false
    t.index ["osis_code"], name: "index_books_on_osis_code", unique: true
    t.index ["position"], name: "index_books_on_position", unique: true
  end

  create_table "chapter_audios", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.integer "chapter", null: false
    t.datetime "created_at", null: false
    t.string "error"
    t.datetime "generated_at"
    t.integer "status", default: 0, null: false
    t.bigint "translation_id", null: false
    t.datetime "updated_at", null: false
    t.string "voice", default: "", null: false
    t.jsonb "verse_timings"
    t.datetime "timings_attempted_at"
    t.index ["book_id"], name: "index_chapter_audios_on_book_id"
    t.index ["translation_id", "book_id", "chapter", "voice"], name: "index_chapter_audios_on_chapter_and_voice", unique: true
    t.index ["translation_id"], name: "index_chapter_audios_on_translation_id"
  end

  create_table "commentaries", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "book_id", null: false
    t.integer "chapter", null: false
    t.datetime "created_at", null: false
    t.string "source", null: false
    t.string "source_name", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "chapter"], name: "index_commentaries_on_book_and_chapter"
    t.index ["book_id"], name: "index_commentaries_on_book_id"
    t.index ["source", "book_id", "chapter"], name: "index_commentaries_unique", unique: true
  end

  create_table "cross_references", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "from_book_id", null: false
    t.integer "from_chapter", null: false
    t.integer "from_verse", null: false
    t.bigint "to_book_id", null: false
    t.integer "to_chapter_end"
    t.integer "to_chapter_start", null: false
    t.integer "to_verse_end"
    t.integer "to_verse_start", null: false
    t.datetime "updated_at", null: false
    t.integer "votes", default: 0, null: false
    t.index ["from_book_id", "from_chapter", "from_verse"], name: "index_xrefs_on_from_location"
    t.index ["to_book_id"], name: "index_cross_references_on_to_book_id"
  end

  create_table "daily_completions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "date", null: false
    t.datetime "created_at", null: false
    t.index ["user_id", "date"], name: "index_daily_completions_on_user_id_and_date", unique: true
  end

  create_table "daily_words", force: :cascade do |t|
    t.date "date", null: false
    t.string "reference", null: false
    t.string "osis_code", null: false
    t.integer "chapter", null: false
    t.integer "verse_start", null: false
    t.integer "verse_end", null: false
    t.string "translation_code", null: false
    t.text "verse_text", null: false
    t.text "reflection"
    t.text "prayer"
    t.datetime "composed_at"
    t.datetime "ai_attempted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_daily_words_on_date", unique: true
  end

  create_table "donations", force: :cascade do |t|
    t.integer "amount_minor", null: false
    t.string "currency", default: "NGN", null: false
    t.string "frequency", default: "one_time", null: false
    t.string "email", null: false
    t.string "name"
    t.boolean "anonymous", default: false, null: false
    t.text "message"
    t.bigint "user_id"
    t.string "status", default: "pending", null: false
    t.string "reference", null: false
    t.string "paystack_plan_code"
    t.datetime "paid_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["reference"], name: "index_donations_on_reference", unique: true
    t.index ["status", "paid_at"], name: "index_donations_on_status_and_paid_at"
    t.index ["user_id"], name: "index_donations_on_user_id"
  end

  create_table "faith_terms", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.string "aliases", default: [], null: false, array: true
    t.text "short_definition", null: false
    t.text "new_believer"
    t.text "explanation"
    t.string "root_strongs", default: [], null: false, array: true
    t.string "key_references", default: [], null: false, array: true
    t.string "related_slugs", default: [], null: false, array: true
    t.integer "position", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.string "reviewed_by"
    t.datetime "reviewed_at"
    t.datetime "edited_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_faith_terms_on_slug", unique: true
    t.index ["status", "position"], name: "index_faith_terms_on_status_and_position"
  end

  create_table "highlights", force: :cascade do |t|
    t.integer "char_end", null: false
    t.integer "char_start", null: false
    t.integer "color", default: 0, null: false
    t.datetime "created_at", null: false
    t.text "note"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "verse_id", null: false
    t.index ["user_id", "verse_id"], name: "index_highlights_on_user_id_and_verse_id"
    t.index ["user_id"], name: "index_highlights_on_user_id"
    t.index ["verse_id"], name: "index_highlights_on_verse_id"
  end

  create_table "illustration_quotas", force: :cascade do |t|
    t.integer "count", default: 0, null: false
    t.datetime "created_at", null: false
    t.date "day", null: false
    t.string "owner_key", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_key", "day"], name: "index_illustration_quotas_on_owner_key_and_day", unique: true
  end

  create_table "lexicon_entries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "definition"
    t.text "derivation"
    t.text "kjv_def"
    t.string "language", null: false
    t.string "lemma"
    t.string "strongs", null: false
    t.string "translit"
    t.datetime "updated_at", null: false
    t.string "pron"
    t.index ["strongs"], name: "index_lexicon_entries_on_strongs", unique: true
  end

  create_table "live_sessions", force: :cascade do |t|
    t.integer "chapter"
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.jsonb "emphasis", default: {}, null: false
    t.datetime "ended_at"
    t.integer "followers_count", default: 0, null: false
    t.string "kind", default: "scripture", null: false
    t.string "osis"
    t.jsonb "passages", default: [], null: false
    t.text "slide_body"
    t.string "slide_image_url"
    t.integer "slide_index"
    t.string "slide_title"
    t.bigint "state_seq", default: 0, null: false
    t.bigint "study_id", null: false
    t.string "translation_code"
    t.datetime "updated_at", null: false
    t.integer "verse_end"
    t.integer "verse_start"
    t.jsonb "slide_word"
    t.index ["code"], name: "index_live_sessions_on_code", unique: true
    t.index ["study_id"], name: "index_live_sessions_on_study_id"
  end

  create_table "media_assets", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", null: false
    t.string "checksum"
    t.bigint "byte_size", default: 0, null: false
    t.string "content_type"
    t.integer "width"
    t.integer "height"
    t.string "media_url", null: false
    t.string "media_public_id"
    t.jsonb "display", default: {}, null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "checksum"], name: "index_media_assets_on_user_id_and_checksum", unique: true, where: "(checksum IS NOT NULL)"
    t.index ["user_id", "media_url"], name: "index_media_assets_on_user_id_and_media_url"
    t.index ["user_id"], name: "index_media_assets_on_user_id"
  end

  create_table "panes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "notes"
    t.integer "position", default: 0, null: false
    t.string "reference"
    t.bigint "study_id", null: false
    t.bigint "translation_id"
    t.datetime "updated_at", null: false
    t.integer "notes_revision", default: 0, null: false
    t.string "focus_verse"
    t.index ["study_id", "position"], name: "index_panes_on_study_id_and_position", unique: true
    t.index ["study_id"], name: "index_panes_on_study_id"
    t.index ["translation_id"], name: "index_panes_on_translation_id"
  end

  create_table "plan_completions", force: :cascade do |t|
    t.datetime "completed_at", null: false
    t.datetime "created_at", null: false
    t.bigint "plan_day_id", null: false
    t.text "reflection"
    t.datetime "updated_at", null: false
    t.index ["plan_day_id"], name: "index_plan_completions_on_plan_day_id"
    t.index ["plan_day_id"], name: "index_plan_completions_unique", unique: true
  end

  create_table "plan_days", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "day_number", null: false
    t.bigint "reading_plan_id", null: false
    t.text "refs", default: "", null: false
    t.datetime "updated_at", null: false
    t.index ["reading_plan_id", "day_number"], name: "index_plan_days_unique", unique: true
    t.index ["reading_plan_id"], name: "index_plan_days_on_reading_plan_id"
  end

  create_table "reading_plans", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "name", null: false
    t.date "start_date", null: false
    t.bigint "study_id"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["study_id"], name: "index_reading_plans_on_study_id"
    t.index ["user_id", "start_date"], name: "index_reading_plans_on_user_id_and_start_date"
    t.index ["user_id"], name: "index_reading_plans_on_user_id"
  end

  create_table "service_templates", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "client_id", null: false
    t.string "name", null: false
    t.jsonb "items", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "client_id"], name: "index_service_templates_on_user_id_and_client_id", unique: true
    t.index ["user_id"], name: "index_service_templates_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "setlist_items", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.integer "kind", default: 0, null: false
    t.string "media_public_id"
    t.string "media_url"
    t.integer "position", default: 0, null: false
    t.string "reference"
    t.bigint "study_id", null: false
    t.string "title"
    t.datetime "updated_at", null: false
    t.string "client_id"
    t.string "arrangement"
    t.jsonb "data", default: {}, null: false
    t.bigint "media_asset_id"
    t.index ["media_asset_id"], name: "index_setlist_items_on_media_asset_id"
    t.index ["study_id", "client_id"], name: "index_setlist_items_on_study_id_and_client_id", unique: true, where: "(client_id IS NOT NULL)"
    t.index ["study_id", "position"], name: "index_setlist_items_on_study_id_and_position"
    t.index ["study_id"], name: "index_setlist_items_on_study_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.bigint "channel_hash", null: false
    t.datetime "created_at", null: false
    t.binary "payload", null: false
    t.index ["channel"], name: "index_solid_cable_messages_on_channel"
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "song_collections", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "client_id", null: false
    t.string "name", null: false
    t.jsonb "titles", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "client_id"], name: "index_song_collections_on_user_id_and_client_id", unique: true
    t.index ["user_id"], name: "index_song_collections_on_user_id"
  end

  create_table "songs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", null: false
    t.text "body"
    t.string "arrangement"
    t.string "author"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "user_id, lower((title)::text)", name: "index_songs_on_user_and_title", unique: true
    t.index ["user_id"], name: "index_songs_on_user_id"
  end

  create_table "studies", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "last_opened_at"
    t.string "name", default: "Untitled Study", null: false
    t.integer "pane_count", default: 1, null: false
    t.string "share_token"
    t.boolean "sync_scroll", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.boolean "quick_present", default: false, null: false
    t.datetime "last_served_at"
    t.datetime "service_kept_at"
    t.date "planned_for"
    t.datetime "archived_at"
    t.bigint "archived_from_id"
    t.string "archive_key"
    t.index ["archive_key"], name: "index_studies_on_archive_key", unique: true, where: "(archive_key IS NOT NULL)"
    t.index ["archived_from_id"], name: "index_studies_on_archived_from_id", where: "(archived_from_id IS NOT NULL)"
    t.index ["share_token"], name: "index_studies_on_share_token", unique: true, where: "(share_token IS NOT NULL)"
    t.index ["user_id", "last_opened_at"], name: "index_studies_on_user_id_and_last_opened_at"
    t.index ["user_id", "last_served_at"], name: "index_studies_on_user_id_and_last_served_at", where: "(last_served_at IS NOT NULL)"
    t.index ["user_id"], name: "index_studies_on_user_id"
    t.index ["user_id"], name: "index_studies_one_quick_present_per_user", unique: true, where: "quick_present"
  end

  create_table "testimonials_nps_responses", force: :cascade do |t|
    t.string "author_id"
    t.text "comment"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "locale"
    t.string "name"
    t.string "page_url"
    t.integer "score", null: false
    t.string "tenant"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["tenant", "score"], name: "index_testimonials_nps_responses_on_tenant_and_score"
  end

  create_table "testimonials_prompt_events", force: :cascade do |t|
    t.string "action", null: false
    t.string "author_id"
    t.datetime "created_at", null: false
    t.string "kind", null: false
    t.string "tenant"
    t.datetime "updated_at", null: false
    t.string "visitor_token"
    t.index ["tenant", "author_id", "kind"], name: "idx_on_tenant_author_id_kind_7af0854255"
    t.index ["tenant", "visitor_token", "kind"], name: "idx_on_tenant_visitor_token_kind_4e6d15c060"
  end

  create_table "testimonials_testimonials", force: :cascade do |t|
    t.string "author_id"
    t.text "best_line"
    t.text "body"
    t.boolean "consent_given", default: false, null: false
    t.string "consent_text"
    t.datetime "created_at", null: false
    t.string "email"
    t.boolean "featured", default: false, null: false
    t.string "kind", default: "text", null: false
    t.string "locale"
    t.string "name"
    t.string "page_url"
    t.integer "rating"
    t.string "source", default: "widget", null: false
    t.string "status", default: "pending", null: false
    t.string "tenant"
    t.string "title_company"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["status"], name: "index_testimonials_testimonials_on_status"
    t.index ["tenant", "status", "consent_given"], name: "idx_on_tenant_status_consent_given_6feaac114c"
    t.index ["tenant", "status"], name: "index_testimonials_testimonials_on_tenant_and_status"
  end

  create_table "translations", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.string "language", default: "en", null: false
    t.string "license", default: "public_domain", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.integer "verse_count"
    t.index ["code"], name: "index_translations_on_code", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.string "email_address", null: false
    t.integer "font_size", default: 0, null: false
    t.datetime "guide_dismissed_at"
    t.string "password_digest", null: false
    t.datetime "tour_completed_at"
    t.datetime "updated_at", null: false
    t.boolean "reviewer", default: false, null: false
    t.boolean "pastor_mode"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "verses", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.integer "chapter", null: false
    t.datetime "created_at", null: false
    t.text "text", null: false
    t.virtual "text_vector", type: :tsvector, as: "to_tsvector('english'::regconfig, COALESCE(text, ''::text))", stored: true
    t.jsonb "tokens"
    t.bigint "translation_id", null: false
    t.datetime "updated_at", null: false
    t.integer "verse_number", null: false
    t.index ["book_id", "chapter"], name: "index_verses_on_book_id_and_chapter"
    t.index ["text_vector"], name: "index_verses_on_text_vector", using: :gin
    t.index ["tokens"], name: "index_verses_on_tokens", using: :gin
    t.index ["translation_id", "book_id", "chapter", "verse_number"], name: "index_verses_unique_location", unique: true
    t.index ["translation_id"], name: "index_verses_on_translation_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "ai_reports", "users"
  add_foreign_key "ai_requests", "studies", on_delete: :cascade
  add_foreign_key "ai_requests", "users", on_delete: :cascade
  add_foreign_key "chapter_audios", "books"
  add_foreign_key "chapter_audios", "translations"
  add_foreign_key "commentaries", "books"
  add_foreign_key "cross_references", "books", column: "from_book_id"
  add_foreign_key "cross_references", "books", column: "to_book_id"
  add_foreign_key "daily_completions", "users"
  add_foreign_key "donations", "users", on_delete: :nullify
  add_foreign_key "highlights", "users"
  add_foreign_key "highlights", "verses"
  add_foreign_key "live_sessions", "studies"
  add_foreign_key "media_assets", "users"
  add_foreign_key "panes", "studies"
  add_foreign_key "panes", "translations"
  add_foreign_key "plan_completions", "plan_days"
  add_foreign_key "plan_days", "reading_plans"
  add_foreign_key "reading_plans", "studies", on_delete: :nullify
  add_foreign_key "reading_plans", "users"
  add_foreign_key "service_templates", "users"
  add_foreign_key "sessions", "users"
  add_foreign_key "setlist_items", "media_assets", on_delete: :nullify
  add_foreign_key "setlist_items", "studies"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "song_collections", "users"
  add_foreign_key "songs", "users"
  add_foreign_key "studies", "studies", column: "archived_from_id", on_delete: :nullify
  add_foreign_key "studies", "users"
  add_foreign_key "verses", "books"
  add_foreign_key "verses", "translations"
end
