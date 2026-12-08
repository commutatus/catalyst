class Catalyst::ConversationRead < ApplicationRecord
  self.table_name = "ct_conversation_reads"
  belongs_to :conversation, class_name: "Catalyst::Conversation"
  belongs_to :user, class_name: Catalyst.config.user_class.to_s, foreign_key: :user_id

  validates :last_read_at, presence: true
end
