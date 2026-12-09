class Catalyst::Message < ApplicationRecord
  self.table_name = "ct_messages"
  enum :direction, {inbound: 0, outbound: 1}
  enum :kind, {message: 0, system_event: 1, note: 2}
  enum :channel, {email: 0, whatsapp: 1, sms: 2}
  enum :provider, {postmark: 0, gupshup: 1, doubletick: 2, twilio: 3, sns: 4}
  enum :status, {queued: 0, sent: 1, delivered: 2, read: 3, failed: 4, received: 5, sending: 6}

  belongs_to :conversation, class_name: "Catalyst::Conversation", inverse_of: :ct_messages
  belongs_to :ct_email_log, class_name: "Catalyst::EmailLog", optional: true
  belongs_to :sent_by, class_name: Catalyst.config.user_class.to_s, optional: true, foreign_key: :sent_by_id
  has_many :ct_message_attachments, foreign_key: :message_id, dependent: :destroy, class_name: "Catalyst::MessageAttachment"

  validates :channel, :provider, presence: true
  validate :channel_matches_conversation, on: :create

  def apply_status!(new_status, occurred_at: nil, error_code: nil, failure_reason: nil)
    Catalyst::OmniChannel::StatusTransitionGuard.apply!(self, new_status, occurred_at: occurred_at,
      error_code: error_code, failure_reason: failure_reason)
  end

  def channel_matches_conversation
    return if conversation.blank? || channel.blank?

    errors.add(:channel, "must match the conversation channel") if conversation.channel != channel
  end
end
