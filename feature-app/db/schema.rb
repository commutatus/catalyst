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

ActiveRecord::Schema[8.1].define(version: 2026_10_28_150000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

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

  create_table "api_tokens", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at"
    t.string "name"
    t.integer "status", default: 0
    t.string "token"
    t.integer "token_type", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "cm_ai_conversations", force: :cascade do |t|
    t.bigint "conversable_id", null: false
    t.string "conversable_type", null: false
    t.datetime "created_at", null: false
    t.bigint "creator_id"
    t.string "creator_type"
    t.datetime "updated_at", null: false
    t.index ["conversable_type", "conversable_id"], name: "index_cm_ai_conversations_on_conversable"
    t.index ["creator_type", "creator_id"], name: "index_cm_ai_conversations_on_creator"
  end

  create_table "cm_ai_messages", force: :cascade do |t|
    t.bigint "cm_ai_conversation_id", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.string "role", null: false
    t.datetime "updated_at", null: false
    t.index ["cm_ai_conversation_id"], name: "index_cm_ai_messages_on_cm_ai_conversation_id"
  end

  create_table "cm_comments", force: :cascade do |t|
    t.bigint "commentable_id"
    t.string "commentable_type"
    t.bigint "commenter_id"
    t.string "commenter_type"
    t.datetime "created_at", null: false
    t.citext "created_by_email"
    t.string "created_by_name"
    t.datetime "updated_at", null: false
    t.index ["commentable_type", "commentable_id"], name: "index_cm_comments_on_commentable"
    t.index ["commenter_type", "commenter_id"], name: "index_cm_comments_on_commenter"
  end

  create_table "cm_cron_job_logs", force: :cascade do |t|
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.bigint "cron_job_id", null: false
    t.text "execution_log"
    t.datetime "started_at"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["cron_job_id"], name: "index_cm_cron_job_logs_on_cron_job_id"
  end

  create_table "cm_cron_jobs", force: :cascade do |t|
    t.string "command", null: false
    t.datetime "created_at", null: false
    t.string "cron_string", null: false
    t.datetime "last_run_at"
    t.string "name", null: false
    t.datetime "next_run_at"
    t.text "notification_emails"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
  end

  create_table "cm_email_logs", force: :cascade do |t|
    t.jsonb "attachment_metadata"
    t.text "bcc"
    t.text "cc"
    t.datetime "created_at", null: false
    t.jsonb "delivery_method_options"
    t.string "error_code"
    t.datetime "failed_at"
    t.text "failure_reason"
    t.string "from_email"
    t.string "from_name"
    t.string "in_reply_to"
    t.string "message_id"
    t.string "module_name"
    t.string "partial_file_path"
    t.text "raw_error_response"
    t.bigint "record_id"
    t.string "record_type"
    t.string "record_url"
    t.string "references"
    t.string "reply_to"
    t.datetime "sent_at"
    t.integer "status", default: 0, null: false
    t.string "subject"
    t.string "template_name"
    t.text "to"
    t.bigint "triggered_by_id"
    t.string "triggered_by_type"
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_cm_email_logs_on_created_at"
    t.index ["message_id"], name: "index_cm_email_logs_on_message_id"
    t.index ["module_name"], name: "index_cm_email_logs_on_module_name"
    t.index ["record_type", "record_id"], name: "index_cm_email_logs_on_record"
    t.index ["status"], name: "index_cm_email_logs_on_status"
    t.index ["triggered_by_id"], name: "index_cm_email_logs_on_triggered_by_id"
  end

  create_table "cm_notifiables", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "notifiable_id", null: false
    t.string "notifiable_type", null: false
    t.integer "notification_type", default: 0, null: false
    t.datetime "updated_at", null: false
    t.string "value", null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_cm_notifiables_on_notifiable"
    t.index ["notification_type"], name: "index_cm_notifiables_on_notification_type"
  end

  create_table "cm_notifications", force: :cascade do |t|
    t.string "action_text"
    t.string "action_url"
    t.text "body"
    t.datetime "created_at", null: false
    t.boolean "is_read", default: false, null: false
    t.string "kind", null: false
    t.bigint "notifiable_id"
    t.string "notifiable_type"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["is_read"], name: "index_cm_notifications_on_is_read"
    t.index ["notifiable_type", "notifiable_id"], name: "index_cm_notifications_on_notifiable"
    t.index ["user_id", "created_at"], name: "index_cm_notifications_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_cm_notifications_on_user_id"
  end

  create_table "cm_permissions", force: :cascade do |t|
    t.string "action_display_name"
    t.string "action_name"
    t.string "ar_model_name"
    t.bigint "cm_role_id", null: false
    t.datetime "created_at", null: false
    t.string "scope_name"
    t.datetime "updated_at", null: false
    t.index ["ar_model_name", "action_name", "cm_role_id"], name: "index_cm_permissions_on_model_action_role", unique: true
    t.index ["cm_role_id"], name: "index_cm_permissions_on_cm_role_id"
  end

  create_table "cm_platform_settings", force: :cascade do |t|
    t.bigint "category_id"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.string "created_by_type"
    t.text "description"
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.string "updated_by_type"
    t.text "value"
    t.index ["category_id"], name: "index_cm_platform_settings_on_category_id"
    t.index ["created_by_type", "created_by_id"], name: "index_cm_platform_settings_on_created_by"
    t.index ["slug"], name: "index_cm_platform_settings_on_slug"
    t.index ["updated_by_type", "updated_by_id"], name: "index_cm_platform_settings_on_updated_by"
  end

  create_table "cm_prompts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.string "created_by_type"
    t.string "name", null: false
    t.citext "slug", null: false
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.string "updated_by_type"
    t.index ["created_by_type", "created_by_id"], name: "index_cm_prompts_on_created_by"
    t.index ["name"], name: "index_cm_prompts_on_name", unique: true
    t.index ["slug"], name: "index_cm_prompts_on_slug", unique: true
    t.index ["updated_by_type", "updated_by_id"], name: "index_cm_prompts_on_updated_by"
  end

  create_table "cm_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.string "default_redirect_path", default: "/cm_admin/users"
    t.string "name"
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.index ["created_by_id"], name: "index_cm_roles_on_created_by_id"
    t.index ["updated_by_id"], name: "index_cm_roles_on_updated_by_id"
  end

  create_table "cm_support_ticket_employees", force: :cascade do |t|
    t.bigint "cm_support_ticket_id", null: false
    t.datetime "created_at", null: false
    t.integer "employee_id", null: false
    t.datetime "updated_at", null: false
    t.index ["cm_support_ticket_id"], name: "index_cm_support_ticket_employees_on_cm_support_ticket_id"
  end

  create_table "cm_support_tickets", force: :cascade do |t|
    t.integer "bridge_status", default: 0
    t.string "browser_name"
    t.string "browser_version"
    t.integer "cm_admin_installation_id"
    t.string "cm_admin_version"
    t.integer "cm_bridge_ticket_id"
    t.datetime "created_at", null: false
    t.citext "created_by_email"
    t.bigint "created_by_id"
    t.string "created_by_name"
    t.text "description"
    t.string "name"
    t.integer "platform_status", default: 0
    t.integer "platform_ticket_id"
    t.integer "priority", default: 0
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.string "updated_by_name"
    t.index ["created_by_id"], name: "index_cm_support_tickets_on_created_by_id"
    t.index ["updated_by_id"], name: "index_cm_support_tickets_on_updated_by_id"
  end

  create_table "cm_user_mentions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "mentionable_id"
    t.string "mentionable_type"
    t.bigint "mentioned_id"
    t.string "mentioned_type"
    t.datetime "updated_at", null: false
    t.index ["mentionable_type", "mentionable_id"], name: "index_cm_user_mentions_on_mentionable"
    t.index ["mentioned_type", "mentioned_id"], name: "index_cm_user_mentions_on_mentioned"
  end

  create_table "cm_webhook_events", force: :cascade do |t|
    t.integer "cm_service"
    t.datetime "created_at", null: false
    t.text "error_message"
    t.string "event_id"
    t.string "event_type", null: false
    t.bigint "eventable_id"
    t.string "eventable_type"
    t.integer "host_service"
    t.datetime "processed_at"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.string "uuid", null: false
    t.index ["cm_service", "event_id", "event_type"], name: "idx_on_cm_service_event_id_event_type_a39dc27451"
    t.index ["cm_service"], name: "index_cm_webhook_events_on_cm_service"
    t.index ["created_at"], name: "index_cm_webhook_events_on_created_at"
    t.index ["event_id"], name: "index_cm_webhook_events_on_event_id"
    t.index ["event_type"], name: "index_cm_webhook_events_on_event_type"
    t.index ["eventable_type", "eventable_id"], name: "index_cm_webhook_events_on_eventable"
    t.index ["eventable_type", "eventable_id"], name: "index_cm_webhook_events_on_eventable_type_and_eventable_id"
    t.index ["host_service", "event_id", "event_type"], name: "idx_on_host_service_event_id_event_type_5ad8fb1d14"
    t.index ["host_service"], name: "index_cm_webhook_events_on_host_service"
    t.index ["status"], name: "index_cm_webhook_events_on_status"
    t.index ["uuid"], name: "index_cm_webhook_events_on_uuid", unique: true
  end

  create_table "constant_maps", force: :cascade do |t|
    t.bigint "constant_id", null: false
    t.datetime "created_at", null: false
    t.bigint "mappable_id"
    t.string "mappable_type"
    t.datetime "updated_at", null: false
    t.index ["constant_id"], name: "index_constant_maps_on_constant_id"
    t.index ["mappable_type", "mappable_id"], name: "index_constant_maps_on_mappable"
  end

  create_table "constants", force: :cascade do |t|
    t.integer "constant_type", null: false
    t.datetime "created_at", null: false
    t.jsonb "meta"
    t.citext "name"
    t.bigint "parent_id"
    t.integer "position"
    t.citext "short_code"
    t.datetime "updated_at", null: false
    t.index ["parent_id"], name: "index_constants_on_parent_id"
  end

  create_table "ct_file_exports", force: :cascade do |t|
    t.string "action_name"
    t.integer "associated_model_id"
    t.string "associated_model_name"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.jsonb "error_report", default: {}
    t.datetime "expires_at"
    t.integer "export_type", default: 0
    t.bigint "exported_by_id", null: false
    t.string "exported_by_type", null: false
    t.jsonb "params", default: {}
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.string "url"
    t.index ["exported_by_type", "exported_by_id"], name: "index_file_exports_on_exported_by"
  end

  create_table "ct_file_imports", force: :cascade do |t|
    t.string "action_name"
    t.bigint "added_by_id", null: false
    t.string "added_by_type", null: false
    t.bigint "associated_model_id"
    t.string "associated_model_name"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.jsonb "error_report"
    t.integer "import_type"
    t.string "importer_class_name"
    t.integer "status"
    t.datetime "updated_at", null: false
    t.index ["added_by_type", "added_by_id"], name: "index_file_imports_on_added_by"
  end

  create_table "ct_form_drafts", force: :cascade do |t|
    t.string "ar_action_name", null: false
    t.string "ar_model_name", null: false
    t.jsonb "attachments", default: {}
    t.datetime "created_at", null: false
    t.jsonb "data", default: {}
    t.datetime "expiry_at"
    t.string "form_id", null: false
    t.bigint "owner_id", null: false
    t.string "owner_type", null: false
    t.string "record_id", default: "new", null: false
    t.integer "step_index"
    t.datetime "updated_at", null: false
    t.index ["form_id"], name: "index_ct_form_drafts_on_form_id", unique: true
    t.index ["owner_type", "owner_id"], name: "index_ct_form_drafts_on_owner"
    t.index ["owner_type", "owner_id"], name: "index_ct_form_drafts_on_owner_type_and_owner_id"
  end

  create_table "ct_page_views", force: :cascade do |t|
    t.string "ar_model_name", null: false
    t.string "associated_ar_model_name", default: "", null: false
    t.datetime "created_at", null: false
    t.jsonb "filter_params", default: {}
    t.string "hidden_columns", default: [], array: true
    t.boolean "is_default", default: false, null: false
    t.citext "name", null: false
    t.bigint "owner_id", null: false
    t.string "owner_type", null: false
    t.integer "records_per_page", default: 20
    t.json "sort_params", default: {}
    t.datetime "updated_at", null: false
    t.integer "view_type", default: 0
    t.string "visible_columns", default: [], array: true
    t.index ["ar_model_name"], name: "index_ct_page_views_on_ar_model_name"
    t.index ["associated_ar_model_name"], name: "index_ct_page_views_on_associated_ar_model_name"
    t.index ["owner_type", "owner_id", "ar_model_name", "associated_ar_model_name"], name: "index_ct_page_views_on_unique_default", unique: true, where: "(is_default = true)"
    t.index ["owner_type", "owner_id"], name: "index_ct_page_views_on_owner"
  end

  create_table "demo_forms", force: :cascade do |t|
    t.integer "age"
    t.string "api_token"
    t.date "birth_date"
    t.bigint "category_ids", default: [], array: true
    t.datetime "created_at", null: false
    t.bigint "currency_id"
    t.text "description"
    t.string "email"
    t.string "form_url"
    t.boolean "is_active"
    t.boolean "is_featured"
    t.datetime "last_login_at"
    t.string "name"
    t.string "phone"
    t.integer "position", default: 0
    t.string "preference"
    t.decimal "price"
    t.date "renewal_date"
    t.integer "status", default: 0
    t.bigint "tag_ids", default: [], array: true
    t.string "theme_color"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["currency_id"], name: "index_demo_forms_on_currency_id"
    t.index ["position"], name: "index_demo_forms_on_position"
    t.index ["user_id"], name: "index_demo_forms_on_user_id"
  end

  create_table "file_exports", force: :cascade do |t|
    t.string "action_name"
    t.integer "associated_model_id"
    t.string "associated_model_name"
    t.datetime "completed_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.jsonb "error_report", default: {}
    t.datetime "expires_at", precision: nil
    t.integer "export_type", default: 0
    t.bigint "exported_by_id", null: false
    t.string "exported_by_type", null: false
    t.jsonb "params", default: {}
    t.integer "status", default: 0
    t.datetime "updated_at", precision: nil, null: false
    t.string "url"
  end

  create_table "file_imports", force: :cascade do |t|
    t.bigint "added_by_id", null: false
    t.string "added_by_type", null: false
    t.string "associated_model_name"
    t.datetime "completed_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.jsonb "error_report"
    t.integer "status"
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "otp_requests", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "delivery_channel"
    t.datetime "expired_at"
    t.string "otp"
    t.integer "status"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.datetime "verified_at"
    t.index ["user_id"], name: "index_otp_requests_on_user_id"
  end

  create_table "performance_resources_1", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_1_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_1_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_1_on_priority"
    t.index ["status"], name: "index_performance_resources_1_on_status"
  end

  create_table "performance_resources_10", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_10_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_10_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_10_on_priority"
    t.index ["status"], name: "index_performance_resources_10_on_status"
  end

  create_table "performance_resources_100", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_100_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_100_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_100_on_priority"
    t.index ["status"], name: "index_performance_resources_100_on_status"
  end

  create_table "performance_resources_11", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_11_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_11_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_11_on_priority"
    t.index ["status"], name: "index_performance_resources_11_on_status"
  end

  create_table "performance_resources_12", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_12_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_12_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_12_on_priority"
    t.index ["status"], name: "index_performance_resources_12_on_status"
  end

  create_table "performance_resources_13", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_13_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_13_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_13_on_priority"
    t.index ["status"], name: "index_performance_resources_13_on_status"
  end

  create_table "performance_resources_14", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_14_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_14_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_14_on_priority"
    t.index ["status"], name: "index_performance_resources_14_on_status"
  end

  create_table "performance_resources_15", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_15_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_15_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_15_on_priority"
    t.index ["status"], name: "index_performance_resources_15_on_status"
  end

  create_table "performance_resources_16", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_16_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_16_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_16_on_priority"
    t.index ["status"], name: "index_performance_resources_16_on_status"
  end

  create_table "performance_resources_17", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_17_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_17_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_17_on_priority"
    t.index ["status"], name: "index_performance_resources_17_on_status"
  end

  create_table "performance_resources_18", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_18_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_18_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_18_on_priority"
    t.index ["status"], name: "index_performance_resources_18_on_status"
  end

  create_table "performance_resources_19", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_19_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_19_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_19_on_priority"
    t.index ["status"], name: "index_performance_resources_19_on_status"
  end

  create_table "performance_resources_2", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_2_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_2_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_2_on_priority"
    t.index ["status"], name: "index_performance_resources_2_on_status"
  end

  create_table "performance_resources_20", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_20_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_20_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_20_on_priority"
    t.index ["status"], name: "index_performance_resources_20_on_status"
  end

  create_table "performance_resources_21", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_21_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_21_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_21_on_priority"
    t.index ["status"], name: "index_performance_resources_21_on_status"
  end

  create_table "performance_resources_22", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_22_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_22_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_22_on_priority"
    t.index ["status"], name: "index_performance_resources_22_on_status"
  end

  create_table "performance_resources_23", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_23_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_23_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_23_on_priority"
    t.index ["status"], name: "index_performance_resources_23_on_status"
  end

  create_table "performance_resources_24", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_24_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_24_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_24_on_priority"
    t.index ["status"], name: "index_performance_resources_24_on_status"
  end

  create_table "performance_resources_25", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_25_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_25_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_25_on_priority"
    t.index ["status"], name: "index_performance_resources_25_on_status"
  end

  create_table "performance_resources_26", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_26_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_26_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_26_on_priority"
    t.index ["status"], name: "index_performance_resources_26_on_status"
  end

  create_table "performance_resources_27", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_27_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_27_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_27_on_priority"
    t.index ["status"], name: "index_performance_resources_27_on_status"
  end

  create_table "performance_resources_28", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_28_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_28_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_28_on_priority"
    t.index ["status"], name: "index_performance_resources_28_on_status"
  end

  create_table "performance_resources_29", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_29_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_29_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_29_on_priority"
    t.index ["status"], name: "index_performance_resources_29_on_status"
  end

  create_table "performance_resources_3", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_3_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_3_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_3_on_priority"
    t.index ["status"], name: "index_performance_resources_3_on_status"
  end

  create_table "performance_resources_30", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_30_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_30_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_30_on_priority"
    t.index ["status"], name: "index_performance_resources_30_on_status"
  end

  create_table "performance_resources_31", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_31_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_31_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_31_on_priority"
    t.index ["status"], name: "index_performance_resources_31_on_status"
  end

  create_table "performance_resources_32", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_32_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_32_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_32_on_priority"
    t.index ["status"], name: "index_performance_resources_32_on_status"
  end

  create_table "performance_resources_33", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_33_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_33_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_33_on_priority"
    t.index ["status"], name: "index_performance_resources_33_on_status"
  end

  create_table "performance_resources_34", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_34_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_34_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_34_on_priority"
    t.index ["status"], name: "index_performance_resources_34_on_status"
  end

  create_table "performance_resources_35", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_35_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_35_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_35_on_priority"
    t.index ["status"], name: "index_performance_resources_35_on_status"
  end

  create_table "performance_resources_36", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_36_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_36_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_36_on_priority"
    t.index ["status"], name: "index_performance_resources_36_on_status"
  end

  create_table "performance_resources_37", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_37_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_37_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_37_on_priority"
    t.index ["status"], name: "index_performance_resources_37_on_status"
  end

  create_table "performance_resources_38", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_38_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_38_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_38_on_priority"
    t.index ["status"], name: "index_performance_resources_38_on_status"
  end

  create_table "performance_resources_39", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_39_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_39_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_39_on_priority"
    t.index ["status"], name: "index_performance_resources_39_on_status"
  end

  create_table "performance_resources_4", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_4_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_4_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_4_on_priority"
    t.index ["status"], name: "index_performance_resources_4_on_status"
  end

  create_table "performance_resources_40", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_40_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_40_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_40_on_priority"
    t.index ["status"], name: "index_performance_resources_40_on_status"
  end

  create_table "performance_resources_41", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_41_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_41_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_41_on_priority"
    t.index ["status"], name: "index_performance_resources_41_on_status"
  end

  create_table "performance_resources_42", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_42_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_42_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_42_on_priority"
    t.index ["status"], name: "index_performance_resources_42_on_status"
  end

  create_table "performance_resources_43", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_43_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_43_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_43_on_priority"
    t.index ["status"], name: "index_performance_resources_43_on_status"
  end

  create_table "performance_resources_44", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_44_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_44_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_44_on_priority"
    t.index ["status"], name: "index_performance_resources_44_on_status"
  end

  create_table "performance_resources_45", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_45_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_45_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_45_on_priority"
    t.index ["status"], name: "index_performance_resources_45_on_status"
  end

  create_table "performance_resources_46", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_46_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_46_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_46_on_priority"
    t.index ["status"], name: "index_performance_resources_46_on_status"
  end

  create_table "performance_resources_47", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_47_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_47_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_47_on_priority"
    t.index ["status"], name: "index_performance_resources_47_on_status"
  end

  create_table "performance_resources_48", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_48_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_48_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_48_on_priority"
    t.index ["status"], name: "index_performance_resources_48_on_status"
  end

  create_table "performance_resources_49", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_49_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_49_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_49_on_priority"
    t.index ["status"], name: "index_performance_resources_49_on_status"
  end

  create_table "performance_resources_5", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_5_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_5_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_5_on_priority"
    t.index ["status"], name: "index_performance_resources_5_on_status"
  end

  create_table "performance_resources_50", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_50_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_50_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_50_on_priority"
    t.index ["status"], name: "index_performance_resources_50_on_status"
  end

  create_table "performance_resources_51", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_51_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_51_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_51_on_priority"
    t.index ["status"], name: "index_performance_resources_51_on_status"
  end

  create_table "performance_resources_52", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_52_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_52_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_52_on_priority"
    t.index ["status"], name: "index_performance_resources_52_on_status"
  end

  create_table "performance_resources_53", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_53_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_53_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_53_on_priority"
    t.index ["status"], name: "index_performance_resources_53_on_status"
  end

  create_table "performance_resources_54", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_54_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_54_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_54_on_priority"
    t.index ["status"], name: "index_performance_resources_54_on_status"
  end

  create_table "performance_resources_55", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_55_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_55_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_55_on_priority"
    t.index ["status"], name: "index_performance_resources_55_on_status"
  end

  create_table "performance_resources_56", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_56_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_56_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_56_on_priority"
    t.index ["status"], name: "index_performance_resources_56_on_status"
  end

  create_table "performance_resources_57", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_57_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_57_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_57_on_priority"
    t.index ["status"], name: "index_performance_resources_57_on_status"
  end

  create_table "performance_resources_58", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_58_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_58_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_58_on_priority"
    t.index ["status"], name: "index_performance_resources_58_on_status"
  end

  create_table "performance_resources_59", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_59_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_59_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_59_on_priority"
    t.index ["status"], name: "index_performance_resources_59_on_status"
  end

  create_table "performance_resources_6", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_6_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_6_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_6_on_priority"
    t.index ["status"], name: "index_performance_resources_6_on_status"
  end

  create_table "performance_resources_60", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_60_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_60_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_60_on_priority"
    t.index ["status"], name: "index_performance_resources_60_on_status"
  end

  create_table "performance_resources_61", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_61_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_61_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_61_on_priority"
    t.index ["status"], name: "index_performance_resources_61_on_status"
  end

  create_table "performance_resources_62", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_62_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_62_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_62_on_priority"
    t.index ["status"], name: "index_performance_resources_62_on_status"
  end

  create_table "performance_resources_63", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_63_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_63_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_63_on_priority"
    t.index ["status"], name: "index_performance_resources_63_on_status"
  end

  create_table "performance_resources_64", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_64_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_64_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_64_on_priority"
    t.index ["status"], name: "index_performance_resources_64_on_status"
  end

  create_table "performance_resources_65", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_65_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_65_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_65_on_priority"
    t.index ["status"], name: "index_performance_resources_65_on_status"
  end

  create_table "performance_resources_66", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_66_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_66_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_66_on_priority"
    t.index ["status"], name: "index_performance_resources_66_on_status"
  end

  create_table "performance_resources_67", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_67_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_67_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_67_on_priority"
    t.index ["status"], name: "index_performance_resources_67_on_status"
  end

  create_table "performance_resources_68", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_68_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_68_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_68_on_priority"
    t.index ["status"], name: "index_performance_resources_68_on_status"
  end

  create_table "performance_resources_69", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_69_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_69_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_69_on_priority"
    t.index ["status"], name: "index_performance_resources_69_on_status"
  end

  create_table "performance_resources_7", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_7_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_7_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_7_on_priority"
    t.index ["status"], name: "index_performance_resources_7_on_status"
  end

  create_table "performance_resources_70", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_70_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_70_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_70_on_priority"
    t.index ["status"], name: "index_performance_resources_70_on_status"
  end

  create_table "performance_resources_71", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_71_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_71_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_71_on_priority"
    t.index ["status"], name: "index_performance_resources_71_on_status"
  end

  create_table "performance_resources_72", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_72_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_72_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_72_on_priority"
    t.index ["status"], name: "index_performance_resources_72_on_status"
  end

  create_table "performance_resources_73", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_73_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_73_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_73_on_priority"
    t.index ["status"], name: "index_performance_resources_73_on_status"
  end

  create_table "performance_resources_74", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_74_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_74_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_74_on_priority"
    t.index ["status"], name: "index_performance_resources_74_on_status"
  end

  create_table "performance_resources_75", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_75_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_75_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_75_on_priority"
    t.index ["status"], name: "index_performance_resources_75_on_status"
  end

  create_table "performance_resources_76", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_76_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_76_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_76_on_priority"
    t.index ["status"], name: "index_performance_resources_76_on_status"
  end

  create_table "performance_resources_77", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_77_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_77_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_77_on_priority"
    t.index ["status"], name: "index_performance_resources_77_on_status"
  end

  create_table "performance_resources_78", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_78_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_78_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_78_on_priority"
    t.index ["status"], name: "index_performance_resources_78_on_status"
  end

  create_table "performance_resources_79", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_79_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_79_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_79_on_priority"
    t.index ["status"], name: "index_performance_resources_79_on_status"
  end

  create_table "performance_resources_8", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_8_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_8_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_8_on_priority"
    t.index ["status"], name: "index_performance_resources_8_on_status"
  end

  create_table "performance_resources_80", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_80_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_80_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_80_on_priority"
    t.index ["status"], name: "index_performance_resources_80_on_status"
  end

  create_table "performance_resources_81", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_81_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_81_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_81_on_priority"
    t.index ["status"], name: "index_performance_resources_81_on_status"
  end

  create_table "performance_resources_82", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_82_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_82_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_82_on_priority"
    t.index ["status"], name: "index_performance_resources_82_on_status"
  end

  create_table "performance_resources_83", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_83_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_83_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_83_on_priority"
    t.index ["status"], name: "index_performance_resources_83_on_status"
  end

  create_table "performance_resources_84", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_84_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_84_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_84_on_priority"
    t.index ["status"], name: "index_performance_resources_84_on_status"
  end

  create_table "performance_resources_85", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_85_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_85_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_85_on_priority"
    t.index ["status"], name: "index_performance_resources_85_on_status"
  end

  create_table "performance_resources_86", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_86_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_86_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_86_on_priority"
    t.index ["status"], name: "index_performance_resources_86_on_status"
  end

  create_table "performance_resources_87", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_87_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_87_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_87_on_priority"
    t.index ["status"], name: "index_performance_resources_87_on_status"
  end

  create_table "performance_resources_88", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_88_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_88_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_88_on_priority"
    t.index ["status"], name: "index_performance_resources_88_on_status"
  end

  create_table "performance_resources_89", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_89_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_89_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_89_on_priority"
    t.index ["status"], name: "index_performance_resources_89_on_status"
  end

  create_table "performance_resources_9", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_9_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_9_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_9_on_priority"
    t.index ["status"], name: "index_performance_resources_9_on_status"
  end

  create_table "performance_resources_90", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_90_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_90_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_90_on_priority"
    t.index ["status"], name: "index_performance_resources_90_on_status"
  end

  create_table "performance_resources_91", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_91_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_91_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_91_on_priority"
    t.index ["status"], name: "index_performance_resources_91_on_status"
  end

  create_table "performance_resources_92", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_92_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_92_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_92_on_priority"
    t.index ["status"], name: "index_performance_resources_92_on_status"
  end

  create_table "performance_resources_93", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_93_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_93_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_93_on_priority"
    t.index ["status"], name: "index_performance_resources_93_on_status"
  end

  create_table "performance_resources_94", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_94_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_94_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_94_on_priority"
    t.index ["status"], name: "index_performance_resources_94_on_status"
  end

  create_table "performance_resources_95", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_95_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_95_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_95_on_priority"
    t.index ["status"], name: "index_performance_resources_95_on_status"
  end

  create_table "performance_resources_96", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_96_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_96_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_96_on_priority"
    t.index ["status"], name: "index_performance_resources_96_on_status"
  end

  create_table "performance_resources_97", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_97_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_97_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_97_on_priority"
    t.index ["status"], name: "index_performance_resources_97_on_status"
  end

  create_table "performance_resources_98", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_98_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_98_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_98_on_priority"
    t.index ["status"], name: "index_performance_resources_98_on_status"
  end

  create_table "performance_resources_99", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "email"
    t.boolean "is_active", default: true
    t.boolean "is_featured", default: false
    t.string "name"
    t.bigint "parent_resource_id"
    t.integer "priority", default: 0
    t.integer "rating"
    t.decimal "score", precision: 10, scale: 2
    t.integer "status", default: 0
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_performance_resources_99_on_category"
    t.index ["parent_resource_id"], name: "index_performance_resources_99_on_parent_resource_id"
    t.index ["priority"], name: "index_performance_resources_99_on_priority"
    t.index ["status"], name: "index_performance_resources_99_on_status"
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

  create_table "translations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "interpolations"
    t.boolean "is_proc", default: false
    t.string "key"
    t.string "locale"
    t.string "scope"
    t.datetime "updated_at", null: false
    t.text "value"
  end

  create_table "users", force: :cascade do |t|
    t.bigint "cm_role_id"
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "first_name"
    t.string "last_name"
    t.string "locale", default: "en"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.datetime "updated_at", null: false
    t.index ["cm_role_id"], name: "index_users_on_cm_role_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "action_name"
    t.string "action_type"
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["action_name"], name: "index_versions_on_action_name"
    t.index ["action_type"], name: "index_versions_on_action_type"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_tokens", "users"
  add_foreign_key "cm_ai_messages", "cm_ai_conversations"
  add_foreign_key "cm_cron_job_logs", "cm_cron_jobs", column: "cron_job_id"
  add_foreign_key "cm_email_logs", "users", column: "triggered_by_id"
  add_foreign_key "cm_notifications", "users"
  add_foreign_key "cm_permissions", "cm_roles"
  add_foreign_key "cm_platform_settings", "constants", column: "category_id"
  add_foreign_key "cm_roles", "users", column: "created_by_id"
  add_foreign_key "cm_roles", "users", column: "updated_by_id"
  add_foreign_key "cm_support_ticket_employees", "cm_support_tickets"
  add_foreign_key "cm_support_tickets", "users", column: "created_by_id"
  add_foreign_key "cm_support_tickets", "users", column: "updated_by_id"
  add_foreign_key "constant_maps", "constants"
  add_foreign_key "constants", "constants", column: "parent_id"
  add_foreign_key "demo_forms", "constants", column: "currency_id"
  add_foreign_key "demo_forms", "users"
  add_foreign_key "otp_requests", "users"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "users", "cm_roles"
end
