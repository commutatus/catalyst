class CreateOmniChannelTables < ActiveRecord::Migration[8.1]
  def change
    create_table :cm_conversations do |t|
      t.integer :channel, null: false, default: 0
      t.integer :status, null: false, default: 0
      t.string :identifier, null: false
      t.string :subject
      t.boolean :is_group, null: false, default: false
      t.jsonb :participants
      t.references :contact, polymorphic: true, null: true
      t.datetime :last_message_at
      t.integer :unread_count, null: false, default: 0
      t.datetime :last_inbound_at

      t.timestamps
    end

    create_table :cm_messages do |t|
      t.references :conversation, null: false, foreign_key: {to_table: :cm_conversations}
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
      t.references :sent_by, null: true, foreign_key: {to_table: :users}
      t.string :error_code
      t.text :failure_reason
      t.jsonb :metadata
      t.datetime :delivered_at
      t.datetime :read_at
      t.datetime :failed_at

      t.timestamps
    end

    create_table :cm_message_attachments do |t|
      t.references :message, null: false, foreign_key: {to_table: :cm_messages}
      t.integer :media_type, null: false, default: 0
      t.integer :disposition, null: false, default: 1
      t.string :filename
      t.string :content_type
      t.bigint :byte_size
      t.string :content_id
      t.text :provider_url

      t.timestamps
    end

    create_table :cm_message_drafts do |t|
      t.references :conversation, null: true, foreign_key: {to_table: :cm_conversations}
      t.integer :channel, null: false
      t.references :user, null: false, foreign_key: {to_table: :users}
      t.string :subject
      t.text :body
      t.jsonb :to_identifiers
      t.jsonb :cc
      t.jsonb :bcc
      t.jsonb :attachment_data

      t.timestamps
    end

    add_index :cm_conversations, :channel
    add_index :cm_conversations, :status
    add_index :cm_conversations, :identifier
    add_index :cm_conversations, :last_message_at
    add_index :cm_conversations, %i[contact_type contact_id]
    # One thread per endpoint for whatsapp (1) / sms (2); email (0) excluded —
    # a contact may have multiple email threads.
    add_index :cm_conversations, %i[channel identifier],
      unique: true,
      where: "channel IN (1, 2)",
      name: "index_cm_conversations_on_channel_identifier_wa_sms"

    add_index :cm_messages, %i[conversation_id created_at]
    # Idempotency: webhook retries dedupe here. Multiple NULLs are allowed
    # (outbound messages have no provider id until the adapter returns one).
    add_index :cm_messages, %i[provider provider_message_id], unique: true
    add_index :cm_messages, :channel
    add_index :cm_messages, :status
    add_index :cm_messages, :cm_email_log_id

    add_index :cm_message_drafts, %i[user_id channel],
      unique: true,
      where: "conversation_id IS NULL",
      name: "index_cm_message_drafts_on_user_channel_null_conversation"
    add_index :cm_message_drafts, %i[user_id channel conversation_id],
      unique: true,
      where: "conversation_id IS NOT NULL",
      name: "index_cm_message_drafts_on_user_channel_conversation"
  end
end
