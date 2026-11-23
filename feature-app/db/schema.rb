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

ActiveRecord::Schema[8.1].define(version: 2026_11_17_123420) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "name", null: false
    t.text "body"
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "api_tokens", force: :cascade do |t|
    t.string "token"
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "token_type", default: 0, null: false
    t.datetime "expires_at"
    t.string "name"
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "blog_categories", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug"
    t.bigint "color_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["color_id"], name: "index_blog_categories_on_color_id"
    t.index ["slug"], name: "index_blog_categories_on_slug", unique: true
  end

  create_table "blog_posts", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.integer "status", default: 0, null: false
    t.string "slug"
    t.boolean "is_featured", default: false, null: false
    t.datetime "published_at"
    t.datetime "archived_at"
    t.bigint "user_id"
    t.bigint "blog_category_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blog_category_id"], name: "index_blog_posts_on_blog_category_id"
    t.index ["user_id"], name: "index_blog_posts_on_user_id"
  end

  create_table "cm_comments", force: :cascade do |t|
    t.string "commenter_type"
    t.bigint "commenter_id"
    t.string "commentable_type"
    t.bigint "commentable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "created_by_name"
    t.citext "created_by_email"
    t.index ["commentable_type", "commentable_id"], name: "index_cm_comments_on_commentable"
    t.index ["commenter_type", "commenter_id"], name: "index_cm_comments_on_commenter"
  end

  create_table "cm_cron_job_logs", force: :cascade do |t|
    t.bigint "cron_job_id", null: false
    t.integer "status", default: 0, null: false
    t.text "execution_log"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cron_job_id"], name: "index_cm_cron_job_logs_on_cron_job_id"
  end

  create_table "cm_cron_jobs", force: :cascade do |t|
    t.string "name", null: false
    t.string "command", null: false
    t.string "cron_string", null: false
    t.datetime "last_run_at"
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cm_email_logs", force: :cascade do |t|
    t.string "message_id"
    t.string "subject"
    t.text "to"
    t.text "cc"
    t.text "bcc"
    t.string "reply_to"
    t.string "from_email"
    t.string "from_name"
    t.integer "status", default: 0, null: false
    t.string "template_name"
    t.string "partial_file_path"
    t.string "in_reply_to"
    t.string "references"
    t.jsonb "delivery_method_options"
    t.jsonb "attachment_metadata"
    t.string "module_name"
    t.string "record_type"
    t.bigint "record_id"
    t.string "record_url"
    t.bigint "triggered_by_id"
    t.string "triggered_by_type"
    t.text "failure_reason"
    t.string "error_code"
    t.text "raw_error_response"
    t.datetime "failed_at"
    t.datetime "sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_cm_email_logs_on_created_at"
    t.index ["message_id"], name: "index_cm_email_logs_on_message_id"
    t.index ["module_name"], name: "index_cm_email_logs_on_module_name"
    t.index ["record_type", "record_id"], name: "index_cm_email_logs_on_record"
    t.index ["status"], name: "index_cm_email_logs_on_status"
    t.index ["triggered_by_id"], name: "index_cm_email_logs_on_triggered_by_id"
  end

  create_table "cm_notifiables", force: :cascade do |t|
    t.string "notifiable_type", null: false
    t.bigint "notifiable_id", null: false
    t.integer "notification_type", default: 0, null: false
    t.string "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_cm_notifiables_on_notifiable"
    t.index ["notification_type"], name: "index_cm_notifiables_on_notification_type"
  end

  create_table "cm_permissions", force: :cascade do |t|
    t.string "action_name"
    t.string "action_display_name"
    t.string "ar_model_name"
    t.string "scope_name"
    t.bigint "cm_role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ar_model_name", "action_name", "cm_role_id"], name: "index_cm_permissions_on_model_action_role", unique: true
    t.index ["cm_role_id"], name: "index_cm_permissions_on_cm_role_id"
  end

  create_table "cm_platform_settings", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.bigint "category_id"
    t.text "description"
    t.text "value"
    t.string "created_by_type"
    t.bigint "created_by_id"
    t.string "updated_by_type"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_cm_platform_settings_on_category_id"
    t.index ["created_by_type", "created_by_id"], name: "index_cm_platform_settings_on_created_by"
    t.index ["slug"], name: "index_cm_platform_settings_on_slug"
    t.index ["updated_by_type", "updated_by_id"], name: "index_cm_platform_settings_on_updated_by"
  end

  create_table "cm_prompts", force: :cascade do |t|
    t.string "name", null: false
    t.citext "slug", null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_cm_prompts_on_created_by_id"
    t.index ["name"], name: "index_cm_prompts_on_name", unique: true
    t.index ["slug"], name: "index_cm_prompts_on_slug", unique: true
    t.index ["updated_by_id"], name: "index_cm_prompts_on_updated_by_id"
  end

  create_table "cm_roles", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "default_redirect_path", default: "/cm_admin/users"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.boolean "is_catalyst_ai_enabled", default: false, null: false
    t.index ["created_by_id"], name: "index_cm_roles_on_created_by_id"
    t.index ["updated_by_id"], name: "index_cm_roles_on_updated_by_id"
  end

  create_table "cm_roles_ct_user_groups", id: false, force: :cascade do |t|
    t.bigint "cm_role_id", null: false
    t.bigint "ct_user_group_id", null: false
    t.index ["cm_role_id", "ct_user_group_id"], name: "idx_on_cm_role_id_ct_user_group_id_56ab3af0b3", unique: true
    t.index ["ct_user_group_id", "cm_role_id"], name: "idx_on_ct_user_group_id_cm_role_id_79c8596ba4"
  end

  create_table "cm_support_ticket_employees", force: :cascade do |t|
    t.bigint "cm_support_ticket_id", null: false
    t.integer "employee_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cm_support_ticket_id"], name: "index_cm_support_ticket_employees_on_cm_support_ticket_id"
  end

  create_table "cm_support_tickets", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "created_by_id"
    t.string "created_by_name"
    t.citext "created_by_email"
    t.string "cm_admin_version"
    t.string "browser_name"
    t.string "browser_version"
    t.integer "cm_bridge_ticket_id"
    t.integer "platform_ticket_id"
    t.integer "cm_admin_installation_id"
    t.integer "platform_status", default: 0
    t.integer "bridge_status", default: 0
    t.integer "priority", default: 0
    t.bigint "updated_by_id"
    t.string "updated_by_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_cm_support_tickets_on_created_by_id"
    t.index ["updated_by_id"], name: "index_cm_support_tickets_on_updated_by_id"
  end

  create_table "cm_user_mentions", force: :cascade do |t|
    t.string "mentioned_type"
    t.bigint "mentioned_id"
    t.string "mentionable_type"
    t.bigint "mentionable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mentionable_type", "mentionable_id"], name: "index_cm_user_mentions_on_mentionable"
    t.index ["mentioned_type", "mentioned_id"], name: "index_cm_user_mentions_on_mentioned"
  end

  create_table "cm_webhook_events", force: :cascade do |t|
    t.integer "cm_service"
    t.integer "host_service"
    t.string "event_type", null: false
    t.integer "status", default: 0, null: false
    t.string "event_id"
    t.string "uuid", null: false
    t.text "error_message"
    t.datetime "processed_at"
    t.string "eventable_type"
    t.bigint "eventable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "recipient_type"
    t.bigint "recipient_id"
    t.string "original_link"
    t.index ["cm_service", "event_id", "event_type"], name: "idx_cm_webhook_events_service_event_dedupe", unique: true
    t.index ["cm_service", "event_id", "event_type"], name: "idx_on_cm_service_event_id_event_type_a39dc27451"
    t.index ["cm_service"], name: "index_cm_webhook_events_on_cm_service"
    t.index ["created_at"], name: "index_cm_webhook_events_on_created_at"
    t.index ["event_id"], name: "index_cm_webhook_events_on_event_id"
    t.index ["event_type"], name: "index_cm_webhook_events_on_event_type"
    t.index ["eventable_type", "eventable_id"], name: "index_cm_webhook_events_on_eventable"
    t.index ["eventable_type", "eventable_id"], name: "index_cm_webhook_events_on_eventable_type_and_eventable_id"
    t.index ["host_service", "event_id", "event_type"], name: "idx_on_host_service_event_id_event_type_5ad8fb1d14"
    t.index ["host_service"], name: "index_cm_webhook_events_on_host_service"
    t.index ["recipient_type", "recipient_id"], name: "index_cm_webhook_events_on_recipient_type_and_recipient_id"
    t.index ["status"], name: "index_cm_webhook_events_on_status"
    t.index ["uuid"], name: "index_cm_webhook_events_on_uuid", unique: true
  end

  create_table "compensatory_leave_credits", force: :cascade do |t|
    t.date "earned_on", null: false
    t.date "expires_on"
    t.decimal "credit_value", precision: 2, scale: 1, null: false
    t.text "reason", null: false
    t.integer "status", default: 0, null: false
    t.jsonb "status_change_log", default: {}, null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_compensatory_leave_credits_on_user_id"
  end

  create_table "constant_maps", force: :cascade do |t|
    t.bigint "constant_id", null: false
    t.string "mappable_type"
    t.bigint "mappable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["constant_id"], name: "index_constant_maps_on_constant_id"
    t.index ["mappable_type", "mappable_id"], name: "index_constant_maps_on_mappable"
  end

  create_table "constants", force: :cascade do |t|
    t.citext "name"
    t.citext "short_code"
    t.bigint "parent_id"
    t.integer "constant_type", null: false
    t.jsonb "meta"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["parent_id"], name: "index_constants_on_parent_id"
  end

  create_table "ct_bot_artifacts", force: :cascade do |t|
    t.bigint "ct_bot_message_id", null: false
    t.integer "kind", null: false
    t.jsonb "payload", default: {}, null: false
    t.jsonb "response"
    t.datetime "closed_at"
    t.string "tool_call_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ct_bot_message_id"], name: "index_ct_bot_artifacts_on_ct_bot_message_id"
  end

  create_table "ct_bot_conversations", force: :cascade do |t|
    t.string "title"
    t.bigint "user_id", null: false
    t.decimal "total_cost_cents", precision: 20, scale: 8, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ruby_llm_model_id"
    t.boolean "cancelled", default: false, null: false
    t.string "claim_token"
    t.datetime "claimed_until"
    t.index ["claimed_until"], name: "index_ct_bot_conversations_on_claimed_until", where: "(claim_token IS NOT NULL)"
    t.index ["created_at"], name: "index_ct_bot_conversations_on_created_at", order: :desc
    t.index ["ruby_llm_model_id"], name: "index_ct_bot_conversations_on_ruby_llm_model_id"
    t.index ["updated_at"], name: "index_ct_bot_conversations_on_updated_at", order: :desc
    t.index ["user_id"], name: "index_ct_bot_conversations_on_user_id"
  end

  create_table "ct_bot_messages", force: :cascade do |t|
    t.bigint "ct_bot_conversation_id", null: false
    t.string "role", null: false
    t.integer "status", default: 0, null: false
    t.boolean "read", default: true, null: false
    t.decimal "total_cost_cents", precision: 20, scale: 8, default: "0.0", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "cache_until_here", default: false, null: false
    t.string "cache_ttl"
    t.text "thinking_text"
    t.text "thinking_signature"
    t.jsonb "citations"
    t.jsonb "server_tool_calls"
    t.jsonb "raw_content"
    t.jsonb "raw_reasoning"
    t.string "phase"
    t.text "continuation"
    t.string "finish_reason"
    t.index ["created_at"], name: "index_ct_bot_messages_on_created_at", order: :desc
    t.index ["ct_bot_conversation_id"], name: "index_ct_bot_messages_on_ct_bot_conversation_id"
  end

  create_table "ct_bot_transcriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "ct_bot_conversation_id"
    t.bigint "ct_bot_message_id"
    t.string "request_id"
    t.integer "status", default: 0, null: false
    t.text "text"
    t.string "error_message"
    t.decimal "total_cost_cents", precision: 20, scale: 8, default: "0.0", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ct_bot_conversation_id"], name: "index_ct_bot_transcriptions_on_ct_bot_conversation_id"
    t.index ["ct_bot_message_id"], name: "index_ct_bot_transcriptions_on_ct_bot_message_id"
    t.index ["user_id"], name: "index_ct_bot_transcriptions_on_user_id"
  end

  create_table "ct_conversation_participants", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.string "identifier", null: false
    t.integer "role", default: 0, null: false
    t.string "contact_type"
    t.bigint "contact_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contact_type", "contact_id"], name: "index_ct_conversation_participants_on_contact"
    t.index ["conversation_id", "identifier"], name: "idx_ct_conversation_participants_uniq", unique: true
    t.index ["conversation_id"], name: "index_ct_conversation_participants_on_conversation_id"
    t.index ["identifier"], name: "index_ct_conversation_participants_on_identifier"
  end

  create_table "ct_conversation_reads", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "user_id", null: false
    t.datetime "last_read_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "user_id"], name: "idx_ct_conversation_reads_uniq", unique: true
    t.index ["conversation_id"], name: "index_ct_conversation_reads_on_conversation_id"
    t.index ["user_id"], name: "index_ct_conversation_reads_on_user_id"
  end

  create_table "ct_conversations", force: :cascade do |t|
    t.integer "channel", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.string "identifier", null: false
    t.string "sender_identifier"
    t.string "subject"
    t.boolean "is_group", default: false, null: false
    t.string "group_key"
    t.string "provider_conversation_sid"
    t.string "contact_type"
    t.bigint "contact_id"
    t.datetime "last_message_at"
    t.datetime "last_inbound_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["channel", "group_key"], name: "index_ct_conversations_on_channel_group_key", unique: true, where: "(group_key IS NOT NULL)"
    t.index ["channel", "sender_identifier", "identifier"], name: "index_ct_conversations_on_channel_sender_identifier", unique: true, where: "(channel = ANY (ARRAY[1, 2]))"
    t.index ["channel"], name: "index_ct_conversations_on_channel"
    t.index ["contact_type", "contact_id"], name: "index_ct_conversations_on_contact"
    t.index ["contact_type", "contact_id"], name: "index_ct_conversations_on_contact_type_and_contact_id"
    t.index ["last_message_at"], name: "index_ct_conversations_on_last_message_at"
    t.index ["provider_conversation_sid"], name: "index_ct_conversations_on_provider_conversation_sid"
    t.index ["status"], name: "index_ct_conversations_on_status"
  end

  create_table "ct_file_exports", force: :cascade do |t|
    t.string "associated_model_name"
    t.string "exported_by_type", null: false
    t.bigint "exported_by_id", null: false
    t.datetime "expires_at"
    t.integer "status", default: 0
    t.jsonb "params", default: {}
    t.integer "associated_model_id"
    t.string "action_name"
    t.string "url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "export_type", default: 0
    t.datetime "completed_at"
    t.jsonb "error_report", default: {}
    t.index ["exported_by_type", "exported_by_id"], name: "index_file_exports_on_exported_by"
  end

  create_table "ct_file_imports", force: :cascade do |t|
    t.string "associated_model_name"
    t.integer "associated_model_id"
    t.string "added_by_type", null: false
    t.bigint "added_by_id", null: false
    t.jsonb "error_report"
    t.datetime "completed_at"
    t.integer "status", default: 3, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "action_name"
    t.string "importer_class_name"
    t.integer "import_type"
    t.index ["added_by_type", "added_by_id"], name: "index_file_imports_on_added_by"
  end

  create_table "ct_form_drafts", force: :cascade do |t|
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.string "form_id", null: false
    t.string "ar_model_name", null: false
    t.string "ar_action_name", null: false
    t.string "record_id", default: "new", null: false
    t.jsonb "data", default: {}
    t.jsonb "attachments", default: {}
    t.integer "step_index"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "expiry_at"
    t.index ["form_id"], name: "index_ct_form_drafts_on_form_id", unique: true
    t.index ["owner_type", "owner_id"], name: "index_ct_form_drafts_on_owner"
  end

  create_table "ct_message_attachments", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.integer "media_type", default: 0, null: false
    t.integer "disposition", default: 1, null: false
    t.string "filename"
    t.string "content_type"
    t.bigint "byte_size"
    t.string "content_id"
    t.text "provider_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_ct_message_attachments_on_message_id"
  end

  create_table "ct_message_drafts", force: :cascade do |t|
    t.bigint "conversation_id"
    t.integer "channel", null: false
    t.bigint "user_id", null: false
    t.string "subject"
    t.text "body"
    t.jsonb "to_identifiers", default: [], null: false
    t.jsonb "cc", default: [], null: false
    t.jsonb "bcc", default: [], null: false
    t.jsonb "attachment_data", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id"], name: "index_ct_message_drafts_on_conversation_id"
    t.index ["user_id", "channel", "conversation_id"], name: "index_ct_message_drafts_on_user_channel_conversation", unique: true, where: "(conversation_id IS NOT NULL)"
    t.index ["user_id", "channel"], name: "index_ct_message_drafts_on_user_channel_null_conversation", unique: true, where: "(conversation_id IS NULL)"
    t.index ["user_id"], name: "index_ct_message_drafts_on_user_id"
  end

  create_table "ct_messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.integer "direction", default: 0, null: false
    t.integer "kind", default: 0, null: false
    t.integer "channel", null: false
    t.integer "provider", null: false
    t.integer "status", default: 0, null: false
    t.string "subject"
    t.text "body_text"
    t.text "body_html"
    t.string "from_identifier"
    t.jsonb "to_identifiers"
    t.string "provider_message_id"
    t.bigint "cm_email_log_id"
    t.bigint "sent_by_id"
    t.string "error_code"
    t.text "failure_reason"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "sending_started_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["channel"], name: "index_ct_messages_on_channel"
    t.index ["cm_email_log_id"], name: "index_ct_messages_on_cm_email_log_id"
    t.index ["conversation_id", "created_at"], name: "index_ct_messages_on_conversation_id_and_created_at"
    t.index ["conversation_id"], name: "index_ct_messages_on_conversation_id"
    t.index ["provider", "provider_message_id"], name: "idx_ct_messages_provider_message_id", unique: true, where: "(provider_message_id IS NOT NULL)"
    t.index ["sent_by_id"], name: "index_ct_messages_on_sent_by_id"
    t.index ["status"], name: "index_ct_messages_on_status"
  end

  create_table "ct_page_views", force: :cascade do |t|
    t.string "owner_type", null: false
    t.bigint "owner_id", null: false
    t.citext "name", null: false
    t.string "ar_model_name", null: false
    t.string "associated_ar_model_name", default: "", null: false
    t.string "visible_columns", default: [], array: true
    t.string "hidden_columns", default: [], array: true
    t.boolean "is_default", default: false, null: false
    t.integer "view_type", default: 0
    t.integer "records_per_page", default: 20
    t.jsonb "filter_params", default: {}
    t.json "sort_params", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ar_model_name"], name: "index_ct_page_views_on_ar_model_name"
    t.index ["associated_ar_model_name"], name: "index_ct_page_views_on_associated_ar_model_name"
    t.index ["owner_type", "owner_id", "ar_model_name", "associated_ar_model_name"], name: "index_ct_page_views_on_unique_default", unique: true, where: "(is_default = true)"
    t.index ["owner_type", "owner_id"], name: "index_ct_page_views_on_owner"
  end

  create_table "ct_user_groups", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_ct_user_groups_on_name", unique: true
  end

  create_table "demo_forms", force: :cascade do |t|
    t.integer "age"
    t.decimal "price"
    t.string "name"
    t.bigint "user_id", null: false
    t.bigint "tag_ids", default: [], array: true
    t.integer "status", default: 0
    t.text "description"
    t.boolean "is_active"
    t.boolean "is_featured"
    t.date "birth_date"
    t.datetime "last_login_at"
    t.bigint "currency_id"
    t.bigint "category_ids", default: [], array: true
    t.string "preference"
    t.string "form_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.string "phone"
    t.string "theme_color"
    t.date "renewal_date"
    t.bigint "budget_cents"
    t.string "formatted_id"
    t.index ["currency_id"], name: "index_demo_forms_on_currency_id"
    t.index ["user_id"], name: "index_demo_forms_on_user_id"
  end

  create_table "employee_leave_balances", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "leave_type_id", null: false
    t.bigint "calendar_year_id"
    t.decimal "total_credited", precision: 6, scale: 1, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_year_id"], name: "index_employee_leave_balances_on_calendar_year_id"
    t.index ["leave_type_id"], name: "index_employee_leave_balances_on_leave_type_id"
    t.index ["user_id", "leave_type_id", "calendar_year_id"], name: "idx_user_leave_type_calendar_year", unique: true
    t.index ["user_id"], name: "index_employee_leave_balances_on_user_id"
  end

  create_table "holidays", force: :cascade do |t|
    t.string "name", null: false
    t.date "date", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_holidays_on_date", unique: true
  end

  create_table "job_application_answers", force: :cascade do |t|
    t.bigint "job_application_id", null: false
    t.bigint "job_question_id", null: false
    t.text "answer"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_job_application_answers_on_created_by_id"
    t.index ["job_application_id", "job_question_id"], name: "idx_on_job_application_id_job_question_id_333c956b56", unique: true
    t.index ["job_application_id"], name: "index_job_application_answers_on_job_application_id"
    t.index ["job_question_id"], name: "index_job_application_answers_on_job_question_id"
    t.index ["updated_by_id"], name: "index_job_application_answers_on_updated_by_id"
  end

  create_table "job_applications", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "user_id", null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_job_applications_on_created_by_id"
    t.index ["job_id", "user_id"], name: "index_job_applications_on_job_id_and_user_id", unique: true
    t.index ["job_id"], name: "index_job_applications_on_job_id"
    t.index ["updated_by_id"], name: "index_job_applications_on_updated_by_id"
    t.index ["user_id"], name: "index_job_applications_on_user_id"
  end

  create_table "job_questions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "question", null: false
    t.boolean "is_required", default: true, null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_job_questions_on_created_by_id"
    t.index ["job_id"], name: "index_job_questions_on_job_id"
    t.index ["updated_by_id"], name: "index_job_questions_on_updated_by_id"
  end

  create_table "jobs", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.integer "status", default: 0, null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_jobs_on_created_by_id"
    t.index ["updated_by_id"], name: "index_jobs_on_updated_by_id"
  end

  create_table "leave_requests", force: :cascade do |t|
    t.date "start_date", null: false
    t.date "end_date", null: false
    t.integer "day_session"
    t.integer "duration_type", null: false
    t.text "reason", null: false
    t.integer "status", default: 0, null: false
    t.jsonb "status_change_log", default: {}, null: false
    t.bigint "leave_type_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["leave_type_id"], name: "index_leave_requests_on_leave_type_id"
    t.index ["user_id"], name: "index_leave_requests_on_user_id"
  end

  create_table "leave_types", force: :cascade do |t|
    t.string "name", null: false
    t.integer "annual_quota"
    t.integer "apply_before_days"
    t.boolean "is_carry_forward", default: false, null: false
    t.integer "maximum_carry_forward_quota"
    t.integer "status", default: 0, null: false
    t.boolean "is_compensatory", default: false, null: false
    t.integer "expiry_days"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "otp_requests", force: :cascade do |t|
    t.string "otp"
    t.datetime "expired_at"
    t.integer "status"
    t.datetime "verified_at"
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "delivery_channel"
    t.index ["user_id"], name: "index_otp_requests_on_user_id"
  end

  create_table "ruby_llm_batches", force: :cascade do |t|
    t.string "provider_batch_id", null: false
    t.string "provider", null: false
    t.string "status", null: false
    t.string "raw_status"
    t.boolean "completed", default: false, null: false
    t.string "chat_type"
    t.string "batch_protocol"
    t.jsonb "chat_ids", default: []
    t.jsonb "request_counts"
    t.jsonb "reported_cost"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "provider_batch_id"], name: "index_ruby_llm_batches_on_provider_and_provider_batch_id", unique: true
    t.index ["status"], name: "index_ruby_llm_batches_on_status"
  end

  create_table "ruby_llm_chat_files", force: :cascade do |t|
    t.string "chat_type", null: false
    t.bigint "chat_id", null: false
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "path", null: false
    t.string "content_type"
    t.bigint "byte_size"
    t.string "digest"
    t.text "text"
    t.string "read_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id", "path"], name: "index_ruby_llm_chat_files_on_chat_type_and_chat_id_and_path"
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_chat_files_on_owner_type_and_owner_id"
  end

  create_table "ruby_llm_mcp_credentials", force: :cascade do |t|
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "key", null: false
    t.text "data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_ruby_llm_mcp_credentials_on_key", unique: true
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_mcp_credentials_on_owner"
  end

  create_table "ruby_llm_models", force: :cascade do |t|
    t.string "model_id", null: false
    t.string "name", null: false
    t.string "provider", null: false
    t.string "family"
    t.datetime "model_created_at"
    t.integer "context_window"
    t.integer "max_output_tokens"
    t.date "knowledge_cutoff"
    t.datetime "unlisted_at"
    t.jsonb "modalities", default: {}
    t.jsonb "capabilities", default: []
    t.jsonb "pricing", default: {}
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["capabilities"], name: "index_ruby_llm_models_on_capabilities", using: :gin
    t.index ["family"], name: "index_ruby_llm_models_on_family"
    t.index ["modalities"], name: "index_ruby_llm_models_on_modalities", using: :gin
    t.index ["provider", "model_id"], name: "index_ruby_llm_models_on_provider_and_model_id", unique: true
    t.index ["provider"], name: "index_ruby_llm_models_on_provider"
  end

  create_table "ruby_llm_provider_files", force: :cascade do |t|
    t.string "blob_key", null: false
    t.string "provider", null: false
    t.string "account", null: false
    t.text "file_id", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blob_key", "provider", "account"], name: "index_ruby_llm_provider_files_uniqueness", unique: true
  end

  create_table "ruby_llm_queued_messages", force: :cascade do |t|
    t.string "chat_type", null: false
    t.bigint "chat_id", null: false
    t.string "sender_type"
    t.bigint "sender_id"
    t.text "content"
    t.boolean "steer", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id"], name: "index_ruby_llm_queued_messages_on_chat_type_and_chat_id"
    t.index ["sender_type", "sender_id"], name: "index_ruby_llm_queued_messages_on_sender_type_and_sender_id"
  end

  create_table "ruby_llm_tool_calls", force: :cascade do |t|
    t.string "message_type", null: false
    t.bigint "message_id", null: false
    t.string "result_type"
    t.bigint "result_id"
    t.string "tool_call_id", null: false
    t.string "provider_call_id"
    t.string "namespace"
    t.string "name", null: false
    t.text "thought_signature"
    t.string "approval"
    t.boolean "remote", default: false, null: false
    t.datetime "claimed_until"
    t.jsonb "arguments", default: {}
    t.jsonb "mcp_state"
    t.jsonb "mcp_result"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_type", "message_id"], name: "index_ruby_llm_tool_calls_on_message_type_and_message_id"
    t.index ["name"], name: "index_ruby_llm_tool_calls_on_name"
    t.index ["result_type", "result_id"], name: "index_ruby_llm_tool_calls_on_result_type_and_result_id"
    t.index ["tool_call_id"], name: "index_ruby_llm_tool_calls_on_tool_call_id", unique: true
  end

  create_table "ruby_llm_usages", force: :cascade do |t|
    t.string "chat_type"
    t.bigint "chat_id"
    t.string "message_type"
    t.bigint "message_id"
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "operation", null: false
    t.string "provider", null: false
    t.string "model", null: false
    t.string "status", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.integer "cache_read_tokens"
    t.integer "cache_write_tokens"
    t.integer "thinking_tokens"
    t.integer "characters"
    t.decimal "audio_seconds", precision: 16, scale: 6
    t.integer "search_units"
    t.jsonb "server_tool_use"
    t.decimal "input_cost", precision: 16, scale: 10
    t.decimal "output_cost", precision: 16, scale: 10
    t.decimal "cache_read_cost", precision: 16, scale: 10
    t.decimal "cache_write_cost", precision: 16, scale: 10
    t.decimal "thinking_cost", precision: 16, scale: 10
    t.decimal "characters_cost", precision: 16, scale: 10
    t.decimal "audio_seconds_cost", precision: 16, scale: 10
    t.decimal "search_units_cost", precision: 16, scale: 10
    t.decimal "total_cost", precision: 16, scale: 10
    t.string "workflow_id"
    t.string "workflow_name"
    t.string "workflow_step_id"
    t.string "workflow_step_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chat_type", "chat_id"], name: "index_ruby_llm_usages_on_chat_type_and_chat_id"
    t.index ["message_type", "message_id"], name: "index_ruby_llm_usages_on_message_type_and_message_id"
    t.index ["owner_type", "owner_id"], name: "index_ruby_llm_usages_on_owner_type_and_owner_id"
    t.index ["status"], name: "index_ruby_llm_usages_on_status"
    t.index ["workflow_id"], name: "index_ruby_llm_usages_on_workflow_id"
    t.check_constraint "operation::text = ANY (ARRAY['chat'::character varying, 'embedding'::character varying, 'moderation'::character varying, 'image'::character varying, 'speech'::character varying, 'transcription'::character varying, 'ocr'::character varying, 'rerank'::character varying, 'judgment'::character varying, 'video'::character varying, 'research'::character varying, 'code_execution'::character varying]::text[])"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'succeeded'::character varying, 'failed'::character varying, 'cancelled'::character varying]::text[])"
  end

  create_table "translations", force: :cascade do |t|
    t.string "scope"
    t.string "locale"
    t.string "key"
    t.text "value"
    t.text "interpolations"
    t.boolean "is_proc", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "first_name"
    t.string "last_name"
    t.bigint "cm_role_id"
    t.index ["cm_role_id"], name: "index_users_on_cm_role_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "event", null: false
    t.string "whodunnit"
    t.text "object"
    t.datetime "created_at"
    t.text "object_changes"
    t.string "action_type"
    t.string "action_name"
    t.index ["action_name"], name: "index_versions_on_action_name"
    t.index ["action_type"], name: "index_versions_on_action_type"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "api_tokens", "users"
  add_foreign_key "blog_categories", "constants", column: "color_id"
  add_foreign_key "blog_posts", "blog_categories"
  add_foreign_key "blog_posts", "users"
  add_foreign_key "cm_cron_job_logs", "cm_cron_jobs", column: "cron_job_id"
  add_foreign_key "cm_email_logs", "users", column: "triggered_by_id"
  add_foreign_key "cm_permissions", "cm_roles"
  add_foreign_key "cm_platform_settings", "constants", column: "category_id"
  add_foreign_key "cm_prompts", "users", column: "created_by_id"
  add_foreign_key "cm_prompts", "users", column: "updated_by_id"
  add_foreign_key "cm_roles", "users", column: "created_by_id"
  add_foreign_key "cm_roles", "users", column: "updated_by_id"
  add_foreign_key "cm_support_ticket_employees", "cm_support_tickets"
  add_foreign_key "cm_support_tickets", "users", column: "created_by_id"
  add_foreign_key "cm_support_tickets", "users", column: "updated_by_id"
  add_foreign_key "compensatory_leave_credits", "users"
  add_foreign_key "constant_maps", "constants"
  add_foreign_key "constants", "constants", column: "parent_id"
  add_foreign_key "ct_bot_artifacts", "ct_bot_messages"
  add_foreign_key "ct_bot_conversations", "ruby_llm_models"
  add_foreign_key "ct_bot_conversations", "users"
  add_foreign_key "ct_bot_messages", "ct_bot_conversations"
  add_foreign_key "ct_bot_transcriptions", "ct_bot_conversations"
  add_foreign_key "ct_bot_transcriptions", "ct_bot_messages"
  add_foreign_key "ct_bot_transcriptions", "users"
  add_foreign_key "ct_conversation_participants", "ct_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "ct_conversation_reads", "ct_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "ct_conversation_reads", "users", on_delete: :cascade
  add_foreign_key "ct_message_attachments", "ct_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "ct_message_drafts", "ct_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "ct_message_drafts", "users", on_delete: :cascade
  add_foreign_key "ct_messages", "cm_email_logs"
  add_foreign_key "ct_messages", "ct_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "ct_messages", "users", column: "sent_by_id", on_delete: :nullify
  add_foreign_key "demo_forms", "constants", column: "currency_id"
  add_foreign_key "demo_forms", "users"
  add_foreign_key "employee_leave_balances", "constants", column: "calendar_year_id"
  add_foreign_key "employee_leave_balances", "leave_types"
  add_foreign_key "employee_leave_balances", "users"
  add_foreign_key "job_application_answers", "job_applications"
  add_foreign_key "job_application_answers", "job_questions"
  add_foreign_key "job_application_answers", "users", column: "created_by_id"
  add_foreign_key "job_application_answers", "users", column: "updated_by_id"
  add_foreign_key "job_applications", "jobs"
  add_foreign_key "job_applications", "users"
  add_foreign_key "job_applications", "users", column: "created_by_id"
  add_foreign_key "job_applications", "users", column: "updated_by_id"
  add_foreign_key "job_questions", "jobs"
  add_foreign_key "job_questions", "users", column: "created_by_id"
  add_foreign_key "job_questions", "users", column: "updated_by_id"
  add_foreign_key "jobs", "users", column: "created_by_id"
  add_foreign_key "jobs", "users", column: "updated_by_id"
  add_foreign_key "leave_requests", "leave_types"
  add_foreign_key "leave_requests", "users"
  add_foreign_key "otp_requests", "users"
  add_foreign_key "users", "cm_roles"
end
