class CtConversationParticipant < ApplicationRecord
  belongs_to :conversation, class_name: "CtConversation"
  belongs_to :contact, polymorphic: true, optional: true

  validates :identifier, presence: true
end
