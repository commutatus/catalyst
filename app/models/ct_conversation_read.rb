class CtConversationRead < ApplicationRecord
  belongs_to :conversation, class_name: "CtConversation"
  belongs_to :user, class_name: CmAdmin.config.user_class.to_s, foreign_key: :user_id

  validates :last_read_at, presence: true
end
