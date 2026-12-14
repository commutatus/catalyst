class Catalyst::MessageDraft < ApplicationRecord
  self.table_name = "ct_message_drafts"
  enum :channel, {email: 0, whatsapp: 1, sms: 2}

  belongs_to :conversation, class_name: "Catalyst::Conversation", optional: true, inverse_of: :ct_message_drafts
  belongs_to :user, class_name: Catalyst.config.user_class.to_s, foreign_key: :user_id

  validates :channel, presence: true

  def self.upsert_for!(user:, channel:, conversation: nil, attributes: {})
    draft = find_or_initialize_by(user: user, channel: channel, conversation_id: conversation&.id)
    draft.update!(attributes)
    draft
  end
end
