require "digest"

class Catalyst::Conversation < ApplicationRecord
  self.table_name = "ct_conversations"
  include Catalyst::Admin::InboxRegistration

  enum :channel, {email: 0, whatsapp: 1, sms: 2}
  enum :status, {open: 0, closed: 1, archived: 2}

  has_many :ct_messages, foreign_key: :conversation_id, dependent: :destroy, class_name: "Catalyst::Message"
  has_many :ct_message_drafts, foreign_key: :conversation_id, dependent: :destroy, class_name: "Catalyst::MessageDraft"
  has_many :ct_conversation_participants, foreign_key: :conversation_id, dependent: :destroy, class_name: "Catalyst::ConversationParticipant"
  has_many :ct_conversation_reads, foreign_key: :conversation_id, dependent: :destroy, class_name: "Catalyst::ConversationRead"
  belongs_to :contact, polymorphic: true, optional: true

  validates :identifier, presence: true

  scope :recent, -> { order(last_message_at: :desc, created_at: :desc) }
  scope :for_identifier, ->(channel, identifier) { where(channel: channel, identifier: identifier) }
  scope :linked_to, ->(contact) { where(contact_type: contact.class.name, contact_id: contact.id) }
  scope :search_across, lambda { |query|
    pattern = "%#{sanitize_sql_like(query)}%"
    where("identifier ILIKE :q OR subject ILIKE :q", q: pattern)
      .or(where(id: Catalyst::Message.where("subject ILIKE :q OR body_text ILIKE :q", q: pattern).select(:conversation_id)))
      .or(where(id: Catalyst::ConversationParticipant.where("identifier ILIKE :q", q: pattern).select(:conversation_id)))
  }

  # Stable identity for a group thread: the same sender and member set always
  # maps to the same key, so a repeated group send reuses the existing thread
  # instead of colliding with a member's 1:1 conversation.
  def self.group_key_for(channel, sender_identifier, identifiers)
    members = ([sender_identifier] + Array(identifiers)).map { |identifier| identifier.to_s.strip }.reject(&:blank?).sort
    "#{channel}-#{Digest::SHA256.hexdigest(members.join("|"))[0, 24]}"
  end

  def self.latest_messages_by_conversation(conversations)
    return {} if conversations.empty?

    Catalyst::Message.where(conversation_id: conversations.map(&:id), kind: :message)
      .select("DISTINCT ON (conversation_id) conversation_id, id, direction, kind, subject, body_text, body_html, created_at")
      .order("conversation_id, created_at DESC, id DESC")
      .index_by(&:conversation_id)
  end

  def post_system_event!(label, action)
    post_event!("#{label} was #{(action == :added) ? "added to" : "removed from"} this thread",
      metadata: {"member_action" => action.to_s, "member_identifier" => label})
  end

  def post_event!(text, metadata: {})
    ct_messages.create!(direction: :outbound, kind: :system_event, channel: channel,
      provider: Catalyst.config.omni_channel.provider_for(channel), status: :received,
      body_text: text, metadata: metadata)
  end

  def participant_identifiers
    ct_conversation_participants.map(&:identifier)
  end

  def add_participants!(identifiers)
    identifiers.map { |identifier| identifier.to_s.strip }.reject(&:blank?).uniq.each do |identifier|
      ct_conversation_participants.create_or_find_by!(identifier: identifier)
    end
  end

  def display_name
    return subject if is_group? && subject.present?
    return participant_identifiers.join(", ") if is_group?
    return identifier if contact.blank?

    Catalyst::OmniChannel::ContactLinker.display_name_for(contact, identifier)
  end

  def thread_messages(channel)
    ct_messages.where(kind: [:message, :system_event], channel: channel)
      .order(:created_at, :id).includes(:ct_message_attachments).to_a
  end

  def register_inbound_message!(at: Time.current)
    with_lock do
      updates = {last_message_at: at, last_inbound_at: at}
      updates[:status] = "open" if closed?
      update!(updates)
    end
  end

  def register_outbound_message!(at: Time.current)
    update!(last_message_at: at)
  end

  def mark_read_for!(user, at: Time.current)
    return unless user

    read = ct_conversation_reads.find_or_initialize_by(user_id: user.id)
    read.update!(last_read_at: at)
  end
end
