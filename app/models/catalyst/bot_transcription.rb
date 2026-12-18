class Catalyst::BotTranscription < ApplicationRecord
  self.table_name = "ct_bot_transcriptions"

  enum :status, {pending: 0, success: 1, failed: 2}

  include Catalyst::Admin::BotTranscription

  has_paper_trail

  has_one_attached :audio

  MAX_AUDIO_SIZE = 25.megabytes
  REQUEST_ID_FORMAT = /\A[\w-]{1,64}\z/

  belongs_to :user, class_name: Catalyst.config.user_class.to_s
  belongs_to :ct_bot_conversation, optional: true, class_name: "Catalyst::BotConversation"
  belongs_to :ct_bot_message, optional: true, class_name: "Catalyst::BotMessage"
  has_many :ruby_llm_usages, -> { chronological }, as: :owner, class_name: "Catalyst::RubyLlmUsage",
    inverse_of: :owner, dependent: :nullify

  monetize :total_cost_cents, allow_nil: true

  validates :audio, presence: true
  validates :request_id, format: {with: REQUEST_ID_FORMAT}
  validate :audio_format_supported, :audio_within_size_limit
  validate :within_usage_limits, on: :create

  scope :only_current_user, -> { where(user: Current.user) }

  before_save :set_completed_at, if: -> { !pending? && completed_at.nil? }
  after_create_commit :enqueue_transcription

  def refresh_total_cost!
    update_column(:total_cost_cents, ruby_llm_usages.sum(:total_cost) * 100)
    ct_bot_conversation&.refresh_total_cost! unless ct_bot_conversation&.destroyed?
  end

  private

  def set_completed_at
    self.completed_at = Time.current
  end

  def enqueue_transcription
    Catalyst::BotTranscriptionJob.perform_later(id)
  end

  def within_usage_limits
    message = Catalyst::BotUsageLimits.new(user).transcription_error if user
    errors.add(:base, message) if message
  end

  def audio_format_supported
    return if !audio.attached? || Catalyst::CtBotTranscriptionService.audio_format(audio.content_type)

    errors.add(:audio, "format is not supported")
  end

  def audio_within_size_limit
    return if !audio.attached? || audio.blob.byte_size <= MAX_AUDIO_SIZE

    errors.add(:audio, "must be smaller than #{MAX_AUDIO_SIZE / 1.megabyte}MB")
  end
end
