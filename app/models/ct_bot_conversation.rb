class CtBotConversation < ApplicationRecord
  include CmAdmin::CtBotConversation

  has_paper_trail

  DEFAULT_GREETING = "Hi! How can I help you today?".freeze
  GREETING_SETTING_SLUG = "ct-bot-greeting".freeze

  belongs_to :user, class_name: CmAdmin.config.user_class.to_s

  has_many :ct_bot_messages, dependent: :destroy
  has_many :ct_bot_artifacts, through: :ct_bot_messages
  has_many :ct_bot_transcriptions, dependent: :nullify

  scope :only_current_user, -> { where(user: Current.user) }

  monetize :total_cost_cents, allow_nil: true

  def self.greeting
    CmAdmin::PlatformSettings.fetch(GREETING_SETTING_SLUG, DEFAULT_GREETING)
  end

  def refresh_total_cost!
    update_column(:total_cost_cents, ct_bot_messages.sum(:total_cost_cents) +
      ct_bot_transcriptions.sum(:total_cost_cents))
  end
end
