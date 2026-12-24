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

ActiveRecord::Schema[8.1].define(version: 2026_12_17_100000) do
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
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "token_type", default: 0, null: false
    t.datetime "expires_at"
    t.string "name"
    t.string "token_digest"
    t.string "token_prefix"
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "billing_invoices", force: :cascade do |t|
    t.string "number", null: false
    t.string "customer_name"
    t.decimal "amount", precision: 12, scale: 2
    t.date "issued_on"
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "billing_line_items", force: :cascade do |t|
    t.bigint "invoice_id", null: false
    t.string "description", null: false
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invoice_id"], name: "index_billing_line_items_on_invoice_id"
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

  create_table "ct_comments", force: :cascade do |t|
    t.string "commenter_type"
    t.bigint "commenter_id"
    t.string "commentable_type"
    t.bigint "commentable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "created_by_name"
    t.citext "created_by_email"
    t.index ["commentable_type", "commentable_id"], name: "index_ct_comments_on_commentable"
    t.index ["commenter_type", "commenter_id"], name: "index_ct_comments_on_commenter"
  end

  create_table "ct_cron_job_logs", force: :cascade do |t|
    t.bigint "cron_job_id", null: false
    t.integer "status", default: 0, null: false
    t.text "execution_log"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cron_job_id"], name: "index_ct_cron_job_logs_on_cron_job_id"
  end

  create_table "ct_cron_jobs", force: :cascade do |t|
    t.string "name", null: false
    t.string "command", null: false
    t.string "cron_string", null: false
    t.datetime "last_run_at"
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ct_email_logs", force: :cascade do |t|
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
    t.string "email_purpose", default: "transactional", null: false
    t.index ["created_at"], name: "index_ct_email_logs_on_created_at"
    t.index ["email_purpose"], name: "index_ct_email_logs_on_email_purpose"
    t.index ["message_id"], name: "index_ct_email_logs_on_message_id"
    t.index ["module_name"], name: "index_ct_email_logs_on_module_name"
    t.index ["record_type", "record_id"], name: "index_ct_email_logs_on_record"
    t.index ["references"], name: "index_ct_email_logs_on_references"
    t.index ["status"], name: "index_ct_email_logs_on_status"
    t.index ["triggered_by_id"], name: "index_ct_email_logs_on_triggered_by_id"
  end

  create_table "ct_email_unsubscriptions", force: :cascade do |t|
    t.citext "email", null: false
    t.string "email_purpose", default: "transactional", null: false
    t.integer "status", default: 0, null: false
    t.datetime "unsubscribed_at"
    t.datetime "resubscribed_at"
    t.bigint "resubscribed_by_id"
    t.bigint "ct_email_log_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email", "email_purpose"], name: "index_ct_email_unsubscriptions_on_email_and_email_purpose", unique: true
    t.index ["email_purpose"], name: "index_ct_email_unsubscriptions_on_email_purpose"
    t.index ["status"], name: "index_ct_email_unsubscriptions_on_status"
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
    t.string "added_by_type", null: false
    t.bigint "added_by_id", null: false
    t.jsonb "error_report"
    t.datetime "completed_at"
    t.integer "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "associated_model_id"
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

  create_table "ct_notifiables", force: :cascade do |t|
    t.string "notifiable_type", null: false
    t.bigint "notifiable_id", null: false
    t.integer "notification_type", default: 0, null: false
    t.string "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_ct_notifiables_on_notifiable"
    t.index ["notification_type"], name: "index_ct_notifiables_on_notification_type"
  end

  create_table "ct_oauth_clients", force: :cascade do |t|
    t.string "client_id", null: false
    t.string "client_name"
    t.jsonb "redirect_uris", default: [], null: false
    t.datetime "metadata_fetched_at"
    t.datetime "metadata_expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_ct_oauth_clients_on_client_id", unique: true
  end

  create_table "ct_oauth_grants", force: :cascade do |t|
    t.bigint "ct_oauth_client_id", null: false
    t.bigint "user_id", null: false
    t.string "code_digest", null: false
    t.string "redirect_uri", null: false
    t.string "code_challenge", null: false
    t.string "resource", null: false
    t.string "scope"
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code_digest"], name: "index_ct_oauth_grants_on_code_digest", unique: true
    t.index ["ct_oauth_client_id"], name: "index_ct_oauth_grants_on_ct_oauth_client_id"
    t.index ["user_id"], name: "index_ct_oauth_grants_on_user_id"
  end

  create_table "ct_oauth_tokens", force: :cascade do |t|
    t.bigint "ct_oauth_client_id", null: false
    t.bigint "ct_oauth_grant_id", null: false
    t.bigint "user_id", null: false
    t.string "access_token_digest", null: false
    t.string "refresh_token_digest", null: false
    t.string "resource", null: false
    t.string "scope"
    t.datetime "access_expires_at", null: false
    t.datetime "refresh_expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["access_token_digest"], name: "index_ct_oauth_tokens_on_access_token_digest", unique: true
    t.index ["ct_oauth_client_id"], name: "index_ct_oauth_tokens_on_ct_oauth_client_id"
    t.index ["ct_oauth_grant_id"], name: "index_ct_oauth_tokens_on_ct_oauth_grant_id"
    t.index ["refresh_token_digest"], name: "index_ct_oauth_tokens_on_refresh_token_digest", unique: true
    t.index ["user_id"], name: "index_ct_oauth_tokens_on_user_id"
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

  create_table "ct_permissions", force: :cascade do |t|
    t.string "action_name"
    t.string "action_display_name"
    t.string "ar_model_name"
    t.string "scope_name"
    t.bigint "ct_role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ar_model_name", "action_name", "ct_role_id"], name: "index_ct_permissions_on_model_action_role", unique: true
    t.index ["ct_role_id"], name: "index_ct_permissions_on_ct_role_id"
  end

  create_table "ct_platform_settings", force: :cascade do |t|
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
    t.index ["category_id"], name: "index_ct_platform_settings_on_category_id"
    t.index ["created_by_type", "created_by_id"], name: "index_ct_platform_settings_on_created_by"
    t.index ["slug"], name: "index_ct_platform_settings_on_slug"
    t.index ["updated_by_type", "updated_by_id"], name: "index_ct_platform_settings_on_updated_by"
  end

  create_table "ct_prompts", force: :cascade do |t|
    t.string "name", null: false
    t.citext "slug", null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_ct_prompts_on_created_by_id"
    t.index ["name"], name: "index_ct_prompts_on_name", unique: true
    t.index ["slug"], name: "index_ct_prompts_on_slug", unique: true
    t.index ["updated_by_id"], name: "index_ct_prompts_on_updated_by_id"
  end

  create_table "ct_roles", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "default_redirect_path", default: "/catalyst/users"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.boolean "is_catalyst_ai_enabled", default: false, null: false
    t.boolean "is_sidekiq_enabled", default: false, null: false
    t.index ["created_by_id"], name: "index_ct_roles_on_created_by_id"
    t.index ["updated_by_id"], name: "index_ct_roles_on_updated_by_id"
  end

  create_table "ct_roles_user_groups", id: false, force: :cascade do |t|
    t.bigint "ct_role_id", null: false
    t.bigint "ct_user_group_id", null: false
    t.index ["ct_role_id", "ct_user_group_id"], name: "index_ct_roles_user_groups_on_ct_role_id_and_ct_user_group_id", unique: true
    t.index ["ct_user_group_id", "ct_role_id"], name: "index_ct_roles_user_groups_on_ct_user_group_id_and_ct_role_id"
  end

  create_table "ct_state_transitions", force: :cascade do |t|
    t.string "transitionable_type", null: false
    t.bigint "transitionable_id", null: false
    t.string "transitioned_by_type"
    t.bigint "transitioned_by_id"
    t.string "state_column", null: false
    t.string "from_state"
    t.string "to_state", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["transitionable_type", "transitionable_id"], name: "index_ct_state_transitions_on_transitionable"
    t.index ["transitioned_by_type", "transitioned_by_id"], name: "index_ct_state_transitions_on_transitioned_by"
  end

  create_table "ct_support_ticket_employees", force: :cascade do |t|
    t.bigint "ct_support_ticket_id", null: false
    t.integer "employee_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ct_support_ticket_id"], name: "index_ct_support_ticket_employees_on_ct_support_ticket_id"
  end

  create_table "ct_support_tickets", force: :cascade do |t|
    t.string "name"
    t.text "description"
    t.bigint "created_by_id"
    t.string "created_by_name"
    t.citext "created_by_email"
    t.string "catalyst_version"
    t.string "browser_name"
    t.string "browser_version"
    t.bigint "ct_bridge_ticket_id"
    t.bigint "platform_ticket_id"
    t.bigint "catalyst_installation_id"
    t.integer "platform_status", default: 0
    t.integer "bridge_status", default: 0
    t.integer "priority", default: 0
    t.bigint "updated_by_id"
    t.string "updated_by_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_ct_support_tickets_on_created_by_id"
    t.index ["updated_by_id"], name: "index_ct_support_tickets_on_updated_by_id"
  end

  create_table "ct_user_groups", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_ct_user_groups_on_name", unique: true
  end

  create_table "ct_user_mentions", force: :cascade do |t|
    t.string "mentioned_type"
    t.bigint "mentioned_id"
    t.string "mentionable_type"
    t.bigint "mentionable_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mentionable_type", "mentionable_id"], name: "index_ct_user_mentions_on_mentionable"
    t.index ["mentioned_type", "mentioned_id"], name: "index_ct_user_mentions_on_mentioned"
  end

  create_table "ct_webhook_events", force: :cascade do |t|
    t.integer "ct_service"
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
    t.index ["created_at"], name: "index_ct_webhook_events_on_created_at"
    t.index ["ct_service", "event_id", "event_type"], name: "idx_on_ct_service_event_id_event_type_0ec8616dcf"
    t.index ["ct_service"], name: "index_ct_webhook_events_on_ct_service"
    t.index ["event_id"], name: "index_ct_webhook_events_on_event_id"
    t.index ["event_type"], name: "index_ct_webhook_events_on_event_type"
    t.index ["eventable_type", "eventable_id"], name: "index_ct_webhook_events_on_eventable"
    t.index ["eventable_type", "eventable_id"], name: "index_ct_webhook_events_on_eventable_type_and_eventable_id"
    t.index ["host_service", "event_id", "event_type"], name: "idx_on_host_service_event_id_event_type_afd1c07be6"
    t.index ["host_service"], name: "index_ct_webhook_events_on_host_service"
    t.index ["recipient_type", "recipient_id"], name: "index_ct_webhook_events_on_recipient_type_and_recipient_id"
    t.index ["status"], name: "index_ct_webhook_events_on_status"
    t.index ["uuid"], name: "index_ct_webhook_events_on_uuid", unique: true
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

  create_table "expense_claims", force: :cascade do |t|
    t.string "title", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.string "status", null: false
    t.integer "payment_state", default: 0, null: false
    t.text "rejection_comment"
    t.text "revision_comment"
    t.datetime "submitted_at"
    t.bigint "user_id"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_expense_claims_on_created_by_id"
    t.index ["status"], name: "index_expense_claims_on_status"
    t.index ["updated_by_id"], name: "index_expense_claims_on_updated_by_id"
    t.index ["user_id"], name: "index_expense_claims_on_user_id"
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
    t.bigint "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "delivery_channel"
    t.citext "email"
    t.index ["email"], name: "index_otp_requests_on_email"
    t.index ["user_id"], name: "index_otp_requests_on_user_id"
  end

  create_table "profiles", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "formatted_id"
    t.string "job_title", null: false
    t.text "biography"
    t.date "birth_date"
    t.string "time_zone", default: "UTC"
    t.citext "alternate_email"
    t.string "mobile_phone"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["alternate_email"], name: "index_profiles_on_alternate_email", unique: true, where: "((alternate_email IS NOT NULL) AND (alternate_email <> ''::citext))"
    t.index ["created_by_id"], name: "index_profiles_on_created_by_id"
    t.index ["formatted_id"], name: "index_profiles_on_formatted_id", unique: true
    t.index ["updated_by_id"], name: "index_profiles_on_updated_by_id"
    t.index ["user_id"], name: "index_profiles_on_user_id", unique: true
  end

  create_table "projects", force: :cascade do |t|
    t.citext "name", null: false
    t.string "formatted_id"
    t.integer "status", default: 0, null: false
    t.jsonb "status_change_log", default: {}, null: false
    t.integer "team_capacity"
    t.decimal "budget_amount", precision: 12, scale: 2
    t.string "focus_areas", default: [], null: false, array: true
    t.string "compliance_checks", default: [], null: false, array: true
    t.bigint "related_project_ids", default: [], null: false, array: true
    t.date "starts_on"
    t.date "ends_on"
    t.datetime "kickoff_at"
    t.text "summary"
    t.citext "contact_email"
    t.string "contact_phone"
    t.boolean "notifications_enabled", default: true, null: false
    t.boolean "sponsor_acknowledged", default: false, null: false
    t.string "delivery_mode"
    t.string "billing_cycle"
    t.string "theme_color", default: "#2563eb"
    t.string "intake_reference"
    t.string "reporting_region"
    t.date "review_on"
    t.string "source_channel", default: "admin"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contact_email"], name: "index_projects_on_contact_email", unique: true, where: "((contact_email IS NOT NULL) AND (contact_email <> ''::citext))"
    t.index ["created_by_id"], name: "index_projects_on_created_by_id"
    t.index ["formatted_id"], name: "index_projects_on_formatted_id", unique: true
    t.index ["name"], name: "index_projects_on_name", unique: true
    t.index ["updated_by_id"], name: "index_projects_on_updated_by_id"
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

  create_table "sub_forms", force: :cascade do |t|
    t.string "name"
    t.integer "position"
    t.bigint "demo_form_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["demo_form_id"], name: "index_sub_forms_on_demo_form_id"
  end

  create_table "task_assignments", force: :cascade do |t|
    t.bigint "task_id", null: false
    t.bigint "user_id", null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_task_assignments_on_created_by_id"
    t.index ["task_id", "user_id"], name: "index_task_assignments_on_task_id_and_user_id", unique: true
    t.index ["task_id"], name: "index_task_assignments_on_task_id"
    t.index ["updated_by_id"], name: "index_task_assignments_on_updated_by_id"
    t.index ["user_id"], name: "index_task_assignments_on_user_id"
  end

  create_table "tasks", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.citext "title", null: false
    t.string "formatted_id"
    t.integer "status", default: 0, null: false
    t.jsonb "status_change_log", default: {}, null: false
    t.integer "position", default: 1, null: false
    t.integer "effort_points"
    t.decimal "estimated_hours", precision: 8, scale: 2
    t.string "workstream"
    t.string "deliverable_formats", default: [], null: false, array: true
    t.string "required_checks", default: [], null: false, array: true
    t.date "starts_on"
    t.date "due_on"
    t.datetime "reminder_at"
    t.text "instructions"
    t.citext "notification_email"
    t.string "escalation_phone"
    t.boolean "is_billable", default: true, null: false
    t.boolean "approval_required", default: false, null: false
    t.string "priority"
    t.string "execution_mode"
    t.string "label_color", default: "#16a34a"
    t.string "external_ticket"
    t.string "support_window"
    t.date "follow_up_on"
    t.string "capture_source", default: "admin"
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_tasks_on_created_by_id"
    t.index ["formatted_id"], name: "index_tasks_on_formatted_id", unique: true
    t.index ["notification_email"], name: "index_tasks_on_notification_email", unique: true, where: "((notification_email IS NOT NULL) AND (notification_email <> ''::citext))"
    t.index ["project_id", "title"], name: "index_tasks_on_project_id_and_title", unique: true
    t.index ["project_id"], name: "index_tasks_on_project_id"
    t.index ["updated_by_id"], name: "index_tasks_on_updated_by_id"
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
    t.bigint "ct_role_id"
    t.index ["ct_role_id"], name: "index_users_on_ct_role_id"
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
  add_foreign_key "billing_line_items", "billing_invoices", column: "invoice_id"
  add_foreign_key "blog_categories", "constants", column: "color_id"
  add_foreign_key "blog_posts", "blog_categories"
  add_foreign_key "blog_posts", "users"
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
  add_foreign_key "ct_cron_job_logs", "ct_cron_jobs", column: "cron_job_id"
  add_foreign_key "ct_email_logs", "users", column: "triggered_by_id"
  add_foreign_key "ct_oauth_grants", "ct_oauth_clients"
  add_foreign_key "ct_oauth_grants", "users", on_delete: :cascade
  add_foreign_key "ct_oauth_tokens", "ct_oauth_clients"
  add_foreign_key "ct_oauth_tokens", "ct_oauth_grants", on_delete: :cascade
  add_foreign_key "ct_oauth_tokens", "users", on_delete: :cascade
  add_foreign_key "ct_permissions", "ct_roles"
  add_foreign_key "ct_platform_settings", "constants", column: "category_id"
  add_foreign_key "ct_prompts", "users", column: "created_by_id"
  add_foreign_key "ct_prompts", "users", column: "updated_by_id"
  add_foreign_key "ct_roles", "users", column: "created_by_id"
  add_foreign_key "ct_roles", "users", column: "updated_by_id"
  add_foreign_key "ct_support_ticket_employees", "ct_support_tickets"
  add_foreign_key "ct_support_tickets", "users", column: "created_by_id"
  add_foreign_key "ct_support_tickets", "users", column: "updated_by_id"
  add_foreign_key "demo_forms", "constants", column: "currency_id"
  add_foreign_key "demo_forms", "users"
  add_foreign_key "employee_leave_balances", "constants", column: "calendar_year_id"
  add_foreign_key "employee_leave_balances", "leave_types"
  add_foreign_key "employee_leave_balances", "users"
  add_foreign_key "expense_claims", "users"
  add_foreign_key "expense_claims", "users", column: "created_by_id"
  add_foreign_key "expense_claims", "users", column: "updated_by_id"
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
  add_foreign_key "profiles", "users"
  add_foreign_key "profiles", "users", column: "created_by_id"
  add_foreign_key "profiles", "users", column: "updated_by_id"
  add_foreign_key "projects", "users", column: "created_by_id"
  add_foreign_key "projects", "users", column: "updated_by_id"
  add_foreign_key "sub_forms", "demo_forms"
  add_foreign_key "task_assignments", "tasks"
  add_foreign_key "task_assignments", "users"
  add_foreign_key "task_assignments", "users", column: "created_by_id"
  add_foreign_key "task_assignments", "users", column: "updated_by_id"
  add_foreign_key "tasks", "projects"
  add_foreign_key "tasks", "users", column: "created_by_id"
  add_foreign_key "tasks", "users", column: "updated_by_id"
  add_foreign_key "users", "ct_roles"
end
