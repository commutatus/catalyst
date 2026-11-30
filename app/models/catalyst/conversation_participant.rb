class Catalyst::ConversationParticipant < ApplicationRecord
  self.table_name = "ct_conversation_participants"
  belongs_to :conversation, class_name: "Catalyst::Conversation"
  belongs_to :contact, polymorphic: true, optional: true

  validates :identifier, presence: true
end
