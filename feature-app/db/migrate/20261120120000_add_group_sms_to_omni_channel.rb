class AddGroupSmsToOmniChannel < ActiveRecord::Migration[8.1]
  def change
    unless column_exists?(:cm_conversations, :group_key)
      add_column :cm_conversations, :group_key, :string
    end
    unless column_exists?(:cm_conversations, :provider_conversation_sid)
      add_column :cm_conversations, :provider_conversation_sid, :string
    end
    unless index_exists?(:cm_conversations, :group_key, name: "index_cm_conversations_on_group_key")
      add_index :cm_conversations, :group_key,
        unique: true,
        where: "group_key IS NOT NULL",
        name: "index_cm_conversations_on_group_key"
    end
    unless index_exists?(:cm_conversations, :provider_conversation_sid, name: "index_cm_conversations_on_provider_conversation_sid")
      add_index :cm_conversations, :provider_conversation_sid,
        name: "index_cm_conversations_on_provider_conversation_sid"
    end
  end
end
