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

ActiveRecord::Schema[8.1].define(version: 2026_10_28_143220) do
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

  create_table "ct_conversations", force: :cascade do |t|
    t.integer "channel", default: 0, null: false
    t.bigint "contact_id"
    t.string "contact_type"
    t.datetime "created_at", null: false
    t.string "identifier", null: false
    t.boolean "is_group", default: false, null: false
    t.datetime "last_inbound_at"
    t.datetime "last_message_at"
    t.jsonb "participants"
    t.integer "status", default: 0, null: false
    t.string "subject"
    t.integer "unread_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["channel", "identifier"], name: "index_ct_conversations_on_channel_identifier_wa_sms", unique: true, where: "(channel = ANY (ARRAY[1, 2]))"
    t.index ["channel"], name: "index_ct_conversations_on_channel"
    t.index ["contact_type", "contact_id"], name: "index_ct_conversations_on_contact"
    t.index ["contact_type", "contact_id"], name: "index_ct_conversations_on_contact_type_and_contact_id"
    t.index ["identifier"], name: "index_ct_conversations_on_identifier"
    t.index ["last_message_at"], name: "index_ct_conversations_on_last_message_at"
    t.index ["status"], name: "index_ct_conversations_on_status"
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
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
  end

  create_table "cm_email_jobs", force: :cascade do |t|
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
    t.index ["created_at"], name: "index_cm_email_jobs_on_created_at"
    t.index ["message_id"], name: "index_cm_email_jobs_on_message_id"
    t.index ["module_name"], name: "index_cm_email_jobs_on_module_name"
    t.index ["status"], name: "index_cm_email_jobs_on_status"
    t.index ["triggered_by_type"], name: "index_cm_email_jobs_on_triggered_by_type"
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

  create_table "ct_message_attachments", force: :cascade do |t|
    t.bigint "byte_size"
    t.string "content_id"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.integer "disposition", default: 1, null: false
    t.string "filename"
    t.integer "media_type", default: 0, null: false
    t.bigint "message_id", null: false
    t.text "provider_url"
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_ct_message_attachments_on_message_id"
  end

  create_table "ct_message_drafts", force: :cascade do |t|
    t.jsonb "attachment_data"
    t.jsonb "bcc"
    t.text "body"
    t.jsonb "cc"
    t.integer "channel", null: false
    t.bigint "conversation_id"
    t.datetime "created_at", null: false
    t.string "subject"
    t.jsonb "to_identifiers"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_id"], name: "index_ct_message_drafts_on_conversation_id"
    t.index ["user_id", "channel", "conversation_id"], name: "index_ct_message_drafts_on_user_channel_conversation", unique: true, where: "(conversation_id IS NOT NULL)"
    t.index ["user_id", "channel"], name: "index_ct_message_drafts_on_user_channel_null_conversation", unique: true, where: "(conversation_id IS NULL)"
    t.index ["user_id"], name: "index_ct_message_drafts_on_user_id"
  end

  create_table "ct_messages", force: :cascade do |t|
    t.text "body_html"
    t.text "body_text"
    t.integer "channel", null: false
    t.bigint "cm_email_log_id"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "delivered_at"
    t.integer "direction", default: 0, null: false
    t.string "error_code"
    t.datetime "failed_at"
    t.text "failure_reason"
    t.string "from_identifier"
    t.integer "kind", default: 0, null: false
    t.jsonb "metadata"
    t.integer "provider", null: false
    t.string "provider_message_id"
    t.datetime "read_at"
    t.bigint "sent_by_id"
    t.integer "status", default: 0, null: false
    t.string "subject"
    t.jsonb "to_identifiers"
    t.datetime "updated_at", null: false
    t.index ["channel"], name: "index_ct_messages_on_channel"
    t.index ["cm_email_log_id"], name: "index_ct_messages_on_cm_email_log_id"
    t.index ["conversation_id", "created_at"], name: "index_ct_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_ct_messages_on_conversation_id"
    t.index ["provider", "provider_message_id"], name: "index_ct_messages_on_provider_and_provider_message_id", unique: true
    t.index ["sent_by_id"], name: "index_ct_messages_on_sent_by_id"
    t.index ["status"], name: "index_ct_messages_on_status"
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
    t.string "name", null: false
    t.citext "slug", null: false
    t.datetime "updated_at", null: false
    t.bigint "updated_by_id"
    t.index ["created_by_id"], name: "index_cm_prompts_on_created_by_id"
    t.index ["name"], name: "index_cm_prompts_on_name", unique: true
    t.index ["slug"], name: "index_cm_prompts_on_slug", unique: true
    t.index ["updated_by_id"], name: "index_cm_prompts_on_updated_by_id"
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
    t.string "preference"
    t.decimal "price"
    t.date "renewal_date"
    t.integer "status", default: 0
    t.bigint "tag_ids", default: [], array: true
    t.string "theme_color"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["currency_id"], name: "index_demo_forms_on_currency_id"
    t.index ["user_id"], name: "index_demo_forms_on_user_id"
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
  add_foreign_key "cm_cron_job_logs", "cm_cron_jobs", column: "cron_job_id"
  add_foreign_key "cm_email_logs", "users", column: "triggered_by_id"
  add_foreign_key "ct_message_attachments", "ct_messages", column: "message_id"
  add_foreign_key "ct_message_drafts", "ct_conversations", column: "conversation_id"
  add_foreign_key "ct_message_drafts", "users"
  add_foreign_key "ct_messages", "ct_conversations", column: "conversation_id"
  add_foreign_key "ct_messages", "users", column: "sent_by_id"
  add_foreign_key "cm_permissions", "cm_roles"
  add_foreign_key "cm_platform_settings", "constants", column: "category_id"
  add_foreign_key "cm_prompts", "users", column: "created_by_id"
  add_foreign_key "cm_prompts", "users", column: "updated_by_id"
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
  add_foreign_key "users", "cm_roles"
end
