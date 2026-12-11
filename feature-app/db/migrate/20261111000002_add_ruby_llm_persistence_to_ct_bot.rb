class AddRubyLlmPersistenceToCtBot < ActiveRecord::Migration[8.1]
  DEFAULT_BOT_MODEL = "deepseek/deepseek-v4.1-flash".freeze
  DEFAULT_BOT_PROVIDER = "openrouter".freeze

  def up
    change_table :ct_bot_conversations, bulk: true do |t|
      t.references :ruby_llm_model, foreign_key: {to_table: :ruby_llm_models}
      t.boolean :cancelled, null: false, default: false
      t.string :claim_token
      t.datetime :claimed_until
    end
    add_index :ct_bot_conversations, :claimed_until, where: "claim_token IS NOT NULL"

    change_column :ct_bot_messages, :role, :string,
      using: "CASE role WHEN 0 THEN 'user' WHEN 1 THEN 'assistant' ELSE 'assistant' END"

    change_table :ct_bot_messages, bulk: true do |t|
      t.boolean :cache_until_here, null: false, default: false
      t.string :cache_ttl
      t.text :thinking_text
      t.text :thinking_signature
      t.jsonb :citations
      t.jsonb :server_tool_calls
      t.jsonb :raw_content
      t.jsonb :raw_reasoning
      t.string :phase
      t.text :continuation
      t.string :finish_reason
    end

    backfill_conversation_models
    rename_message_attachments
  end

  def down
    execute "UPDATE active_storage_attachments SET name = 'files' " \
            "WHERE record_type = 'CtBotMessage' AND name = 'attachments'"

    change_table :ct_bot_messages, bulk: true do |t|
      t.remove :cache_until_here, :cache_ttl, :thinking_text, :thinking_signature,
        :citations, :server_tool_calls, :raw_content, :raw_reasoning, :phase, :continuation, :finish_reason
    end
    change_column :ct_bot_messages, :role, :integer, using: "CASE role WHEN 'user' THEN 0 ELSE 1 END"

    remove_index :ct_bot_conversations, :claimed_until
    change_table :ct_bot_conversations, bulk: true do |t|
      t.remove :ruby_llm_model_id, :cancelled, :claim_token, :claimed_until
    end
  end

  private

  def backfill_conversation_models
    execute "INSERT INTO ruby_llm_models (model_id, name, provider, modalities, capabilities, pricing, metadata, created_at, updated_at) " \
            "VALUES (#{quoted(DEFAULT_BOT_MODEL)}, #{quoted(DEFAULT_BOT_MODEL)}, #{quoted(DEFAULT_BOT_PROVIDER)}, " \
            "'{}', '[]', '{}', '{}', NOW(), NOW()) ON CONFLICT (provider, model_id) DO NOTHING"
    execute "UPDATE ct_bot_conversations SET ruby_llm_model_id = " \
            "(SELECT id FROM ruby_llm_models WHERE provider = #{quoted(DEFAULT_BOT_PROVIDER)} " \
            "AND model_id = #{quoted(DEFAULT_BOT_MODEL)}) WHERE ruby_llm_model_id IS NULL"
  end

  def rename_message_attachments
    execute "UPDATE active_storage_attachments SET name = 'attachments' " \
            "WHERE record_type = 'CtBotMessage' AND name = 'files'"
  end

  def quoted(value)
    ActiveRecord::Base.connection.quote(value)
  end
end
