class Catalyst::BotMessage < ApplicationRecord
  self.table_name = "ct_bot_messages"

  enum :role, {user: "user", assistant: "assistant", system: "system", tool: "tool"}
  enum :status, {pending: 0, success: 1, failed: 2}

  acts_as_message chat: :ct_bot_conversation, chat_class: "Catalyst::BotConversation",
    chat_foreign_key: :ct_bot_conversation_id, touch_chat: true, broadcasts: false

  has_many :ruby_llm_usages, -> { chronological }, as: :message, class_name: "Catalyst::RubyLlmUsage",
    inverse_of: :message, dependent: :nullify

  include Catalyst::Admin::BotMessage

  has_paper_trail

  has_rich_text :content

  MAX_FILE_SIZE = 10.megabytes
  UNKNOWN_FILE_TYPE = "application/octet-stream".freeze

  # Set when a card answer posts the message. A typed answer is checked on the card, and the reply checks daily limits.
  attr_accessor :artifact_reply

  has_many :ct_bot_artifacts, -> { order(:id) }, dependent: :destroy, inverse_of: :ct_bot_message,
    class_name: "Catalyst::BotArtifact", foreign_key: :ct_bot_message_id
  has_many :ct_bot_transcriptions, dependent: :nullify, class_name: "Catalyst::BotTranscription",
    foreign_key: :ct_bot_message_id

  monetize :total_cost_cents, allow_nil: true

  validates :content, presence: true,
    unless: -> { (assistant? && pending?) || attachments.attached? || system? || tool? }
  validate :files_within_size_limit
  validate :within_message_limits, on: :create, if: -> { user? && !artifact_reply }
  validate :previous_message_processed, on: :create, if: :user?

  scope :unread, -> { where(read: false) }
  scope :visible, -> { where(role: %w[user assistant]) }
  scope :only_current_user, -> { where(ct_bot_conversation: Catalyst::BotConversation.only_current_user) }

  before_save :mark_success, if: -> { pending? && (system? || tool? || finish_reason.present?) }
  before_save :set_completed_at, if: -> { !pending? && completed_at.nil? }
  after_create_commit :request_reply, if: :user?
  after_destroy_commit :refresh_conversation_total_cost

  def unread?
    !read
  end

  def broadcast
    html = Catalyst::CtBotConversationsController.render(partial: "catalyst/chat_widget/ct_bot_message",
      locals: {message: self})
    ActionCable.server.broadcast(Catalyst::CtBotChannel.broadcasting_for_conversation(ct_bot_conversation_id),
      {id: ActionView::RecordIdentifier.dom_id(self), html:})
  end

  def refresh_total_cost!
    update_column(:total_cost_cents, ruby_llm_usages.sum(:total_cost) * 100)
    refresh_conversation_total_cost
  end

  private

  # The model copies the prompt into its own replies when it sees it in the history.
  def extract_content
    text = super
    prompt = Catalyst::CtBotReplyService::CONFIRMATION_PROMPT
    return text unless assistant? && text.to_s.include?(prompt) && tool_call?

    text.gsub(/\s*#{Regexp.escape(prompt)}/, "").strip
  end

  def set_completed_at
    self.completed_at = Time.current
  end

  def mark_success
    self.status = :success
  end

  def refresh_conversation_total_cost
    ct_bot_conversation.refresh_total_cost! unless ct_bot_conversation.destroyed?
  end

  def previous_message_processed
    return if ct_bot_conversation.nil?

    processing = ct_bot_conversation.running? || ct_bot_conversation.ct_bot_messages.last&.user?
    errors.add(:base, "cannot be sent while the previous message is still processing") if processing
  end

  def within_message_limits
    max_length = Catalyst::BotUsageLimits[:message_length]
    if max_length && content.to_plain_text.length > max_length
      errors.add(:content, "is too long (maximum is #{max_length} characters)")
    end
    files_within_limits
    usage_error = Catalyst::BotUsageLimits.new(ct_bot_conversation.user, ct_bot_conversation).message_error if ct_bot_conversation&.user
    errors.add(:base, usage_error) if usage_error
  end

  def files_within_limits
    max_files = Catalyst::BotUsageLimits[:attachments_per_message]
    errors.add(:attachments, "can't be more than #{max_files}") if max_files && attachments.size > max_files

    types = Catalyst::BotUsageLimits[:attachment_types]
    return if types.nil?

    unsupported = attachments.reject { |file| types.include?(file_type(file)) }.map { |file| file.filename.to_s }
    errors.add(:attachments, "have an unsupported type: #{unsupported.join(", ")}") if unsupported.any?
  end

  def file_type(file)
    type = file.content_type.to_s.split(";").first
    (type.blank? || type == UNKNOWN_FILE_TYPE) ? Marcel::MimeType.for(name: file.filename.to_s) : type
  end

  def files_within_size_limit
    return if attachments.none? { |file| file.blob.byte_size > MAX_FILE_SIZE }

    errors.add(:attachments, "must be smaller than #{MAX_FILE_SIZE / 1.megabyte}MB each")
  end

  def request_reply
    ct_bot_conversation.ct_bot_artifacts.where(closed_at: nil).update_all(closed_at: Time.current)
    Catalyst::BotReplyJob.perform_later(ct_bot_conversation_id)
  end
end
