class CtConversationParticipant < ApplicationRecord
  belongs_to :conversation, class_name: "CtConversation"
  belongs_to :contact, polymorphic: true, optional: true

  enum :role, {member: 0, agent: 1}

  validates :identifier, presence: true
end
