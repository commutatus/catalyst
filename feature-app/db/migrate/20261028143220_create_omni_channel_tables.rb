class CreateOmniChannelTables < ActiveRecord::Migration[8.1]
  def up
    create_table :ct_conversations do |t|
      t.integer :channel, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.string :identifier, null: false
      t.string :sender_identifier
      t.string :subject
      t.boolean :is_group, null: false, default: false
      t.string :group_key
      t.string :provider_conversation_sid
      t.references :contact, polymorphic: true, null: true
      t.datetime :last_message_at
      t.datetime :last_inbound_at

      t.timestamps
    end

    create_table :ct_messages do |t|
      t.references :conversation, null: false, foreign_key: {to_table: :ct_conversations, on_delete: :cascade}
      t.integer :direction, null: false, default: 0
      t.integer :kind, null: false, default: 0
      t.integer :channel, null: false
      t.integer :provider, null: false
      t.integer :status, null: false, default: 0
      t.string :subject
      t.text :body_text
      t.text :body_html
      t.string :from_identifier
      t.jsonb :to_identifiers
      t.string :provider_message_id
      t.bigint :cm_email_log_id
      t.references :sent_by, null: true, foreign_key: {to_table: :users, on_delete: :nullify}
      t.string :error_code
      t.text :failure_reason
      t.jsonb :metadata, null: false, default: {}
      t.datetime :sent_at
      t.datetime :delivered_at
      t.datetime :read_at
      t.datetime :sending_started_at
      t.datetime :failed_at

      t.timestamps
    end

    create_table :ct_message_attachments do |t|
      t.references :message, null: false, foreign_key: {to_table: :ct_messages, on_delete: :cascade}
      t.integer :media_type, null: false, default: 0
      t.integer :disposition, null: false, default: 1
      t.string :filename
      t.string :content_type
      t.bigint :byte_size
      t.string :content_id
      t.text :provider_url

      t.timestamps
    end

    create_table :ct_message_drafts do |t|
      t.references :conversation, null: true, foreign_key: {to_table: :ct_conversations, on_delete: :cascade}
      t.integer :channel, null: false
      t.references :user, null: false, foreign_key: {to_table: :users, on_delete: :cascade}
      t.string :subject
      t.text :body
      t.jsonb :to_identifiers, null: false, default: []
      t.jsonb :cc, null: false, default: []
      t.jsonb :bcc, null: false, default: []
      t.jsonb :attachment_data, null: false, default: []

      t.timestamps
    end

    create_table :ct_conversation_participants do |t|
      t.references :conversation, null: false, foreign_key: {to_table: :ct_conversations, on_delete: :cascade}
      t.string :identifier, null: false
      t.integer :role, null: false, default: 0
      t.references :contact, polymorphic: true, null: true

      t.timestamps
    end

    create_table :ct_conversation_reads do |t|
      t.references :conversation, null: false, foreign_key: {to_table: :ct_conversations, on_delete: :cascade}
      t.references :user, null: false, foreign_key: {to_table: :users, on_delete: :cascade}
      t.datetime :last_read_at, null: false

      t.timestamps
    end

    add_index :ct_conversations, :channel
    add_index :ct_conversations, :status
    add_index :ct_conversations, :last_message_at
    add_index :ct_conversations, :provider_conversation_sid
    # One thread per (sender, endpoint) for whatsapp (1) / sms (2); email (0)
    # excluded — a contact may have multiple email threads.
    add_index :ct_conversations, %i[channel sender_identifier identifier],
      unique: true,
      where: "channel IN (1, 2)",
      name: "index_ct_conversations_on_channel_sender_identifier"
    add_index :ct_conversations, %i[channel group_key],
      unique: true,
      where: "group_key IS NOT NULL",
      name: "index_ct_conversations_on_channel_group_key"

    add_index :ct_messages, %i[conversation_id created_at]
    # Idempotency: webhook retries dedupe here. Partial because outbound
    # messages have no provider id until the adapter returns one.
    add_index :ct_messages, %i[provider provider_message_id],
      unique: true,
      where: "provider_message_id IS NOT NULL",
      name: "idx_ct_messages_provider_message_id"
    add_index :ct_messages, :channel
    add_index :ct_messages, :status
    add_index :ct_messages, :cm_email_log_id

    add_index :ct_message_drafts, %i[user_id channel],
      unique: true,
      where: "conversation_id IS NULL",
      name: "index_ct_message_drafts_on_user_channel_null_conversation"
    add_index :ct_message_drafts, %i[user_id channel conversation_id],
      unique: true,
      where: "conversation_id IS NOT NULL",
      name: "index_ct_message_drafts_on_user_channel_conversation"

    add_index :ct_conversation_participants, %i[conversation_id identifier],
      unique: true,
      name: "idx_ct_conversation_participants_uniq"
    add_index :ct_conversation_participants, :identifier

    add_index :ct_conversation_reads, %i[conversation_id user_id],
      unique: true,
      name: "idx_ct_conversation_reads_uniq"

    if table_exists?(:cm_webhook_events)
      execute <<~SQL
        DELETE FROM cm_webhook_events a
        USING cm_webhook_events b
        WHERE a.id < b.id
          AND a.cm_service = b.cm_service
          AND a.event_id = b.event_id
          AND a.event_type = b.event_type
      SQL
      if index_exists?(:cm_webhook_events, name: "idx_on_cm_service_event_id_event_type_a39dc27451")
        remove_index :cm_webhook_events, name: "idx_on_cm_service_event_id_event_type_a39dc27451"
      end
      add_index :cm_webhook_events, %i[cm_service event_id event_type],
        unique: true,
        name: "idx_cm_webhook_events_service_event_dedupe"
    end

    if table_exists?(:cm_email_logs)
      add_foreign_key :ct_messages, :cm_email_logs, column: :cm_email_log_id
    end
  end

  def down
    if index_exists?(:cm_webhook_events, name: "idx_cm_webhook_events_service_event_dedupe")
      remove_index :cm_webhook_events, name: "idx_cm_webhook_events_service_event_dedupe"
    end
    if table_exists?(:cm_webhook_events) && !index_exists?(:cm_webhook_events, name: "idx_on_cm_service_event_id_event_type_a39dc27451")
      add_index :cm_webhook_events, %i[cm_service event_id event_type],
        name: "idx_on_cm_service_event_id_event_type_a39dc27451"
    end

    drop_table :ct_conversation_reads
    drop_table :ct_conversation_participants
    drop_table :ct_message_drafts
    drop_table :ct_message_attachments
    drop_table :ct_messages
    drop_table :ct_conversations
  end
end
