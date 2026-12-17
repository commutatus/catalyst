class Catalyst::BotConversation < ApplicationRecord
  self.table_name = "ct_bot_conversations"

  include Catalyst::Admin::BotConversation

  acts_as_chat messages: :ct_bot_messages, message_class: "Catalyst::BotMessage",
    messages_foreign_key: :ct_bot_conversation_id, owner: :user

  has_many :ruby_llm_usages, -> { chronological }, as: :chat, class_name: "Catalyst::RubyLlmUsage",
    inverse_of: :chat, dependent: :nullify

  has_paper_trail skip: %i[claim_token claimed_until]

  DEFAULT_GREETING = "Hi! How can I help you today?".freeze
  GREETING_SETTING_SLUG = "ct-bot-greeting".freeze

  belongs_to :user, class_name: Catalyst.config.user_class.to_s

  has_many :ct_bot_artifacts, through: :ct_bot_messages
  has_many :ct_bot_transcriptions, dependent: :nullify, class_name: "Catalyst::BotTranscription",
    foreign_key: :ct_bot_conversation_id

  scope :only_current_user, -> { where(user: Current.user) }

  monetize :total_cost_cents, allow_nil: true

  def self.greeting
    Catalyst::PlatformSettings.fetch(GREETING_SETTING_SLUG, DEFAULT_GREETING)
  end

  # The steps of the skill when the latest user message is a slash command, for BotAgent to add to
  # the request. Only that turn gets them: a later question must not be answered as the old skill.
  def skill_instructions
    latest = ct_bot_messages.user.order(:id).last
    Catalyst::Mcp::Prompts::Command.instructions_for(latest&.content&.to_plain_text, user)
  end

  def refresh_total_cost!
    update_column(:total_cost_cents, ct_bot_messages.sum(:total_cost_cents) +
      ct_bot_transcriptions.sum(:total_cost_cents))
  end
end
