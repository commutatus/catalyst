class CtBotConversation < ApplicationRecord
  include CmAdmin::CtBotConversation

  has_paper_trail

  DEFAULT_GREETING = 'Hi! How can I help you today?'.freeze
  GREETING_SETTING_SLUG = 'ct-bot-greeting'.freeze

  belongs_to :user, class_name: CmAdmin.config.user_class.to_s

  has_many :ct_bot_messages, dependent: :destroy
  has_many :ct_bot_artifacts, through: :ct_bot_messages

  def self.greeting
    PLATFORM_SETTINGS[GREETING_SETTING_SLUG].presence || DEFAULT_GREETING
  end
end
