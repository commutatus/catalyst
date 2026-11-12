class CtBotTranscription < ApplicationRecord
  enum :status, {pending: 0, success: 1, failed: 2}

  include CmAdmin::CtBotTranscription

  has_paper_trail

  has_one_attached :audio

  MAX_AUDIO_SIZE = 25.megabytes
  REQUEST_ID_FORMAT = /\A[\w-]{1,64}\z/

  belongs_to :user, class_name: CmAdmin.config.user_class.to_s
  belongs_to :ct_bot_conversation, optional: true
  belongs_to :ct_bot_message, optional: true
  has_many :cost_trackings, -> { order(:id) }, class_name: "CtCostTracking", as: :trackable,
    dependent: :destroy, inverse_of: :trackable
  has_many :ruby_llm_usages, -> { chronological }, as: :owner, class_name: "RubyLLM::ActiveRecord::Usage",
    inverse_of: :owner, dependent: :nullify

  monetize :total_cost_cents, allow_nil: true

  validates :audio, presence: true
  validates :request_id, format: {with: REQUEST_ID_FORMAT}
  validate :audio_format_supported, :audio_within_size_limit

  scope :only_current_user, -> { where(user: Current.user) }

  before_save :set_completed_at, if: -> { !pending? && completed_at.nil? }
  after_create_commit :enqueue_transcription

  def refresh_total_cost!
    update_column(:total_cost_cents, cost_trackings.sum(:total_cost_cents))
    ct_bot_conversation&.refresh_total_cost! unless ct_bot_conversation&.destroyed?
  end

  private

  def set_completed_at
    self.completed_at = Time.current
  end

  def enqueue_transcription
    CtBotTranscriptionJob.perform_later(id)
  end

  def audio_format_supported
    return if !audio.attached? || CmAdmin::CtBotTranscriptionService.audio_format(audio.content_type)

    errors.add(:audio, "format is not supported")
  end

  def audio_within_size_limit
    return if !audio.attached? || audio.blob.byte_size <= MAX_AUDIO_SIZE

    errors.add(:audio, "must be smaller than #{MAX_AUDIO_SIZE / 1.megabyte}MB")
  end
end
