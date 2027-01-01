module Catalyst
  class BotUsageLimits
    DEFAULTS = {
      tool_rounds_per_reply: 1000,
      reply_tokens: 16_000,
      message_length: 20_000,
      attachments_per_message: 5,
      attachment_types: %w[
        image/png image/jpeg image/gif image/webp application/pdf text/plain text/csv text/markdown application/json
        application/vnd.ms-excel application/vnd.openxmlformats-officedocument.spreadsheetml.sheet
        application/vnd.openxmlformats-officedocument.wordprocessingml.document
      ].freeze,
      messages_per_minute: 10,
      messages_per_day: 200,
      transcriptions_per_minute: 10,
      transcriptions_per_day: 50,
      cost_per_chat: 10,
      cost_per_day: 100
    }.freeze

    RATE_MESSAGE = "You're sending requests too quickly. Please wait a minute and try again.".freeze
    DAILY_MESSAGE = "You've reached the daily limit for Catalyst AI. Please try again later.".freeze
    CHAT_COST_MESSAGE = "This chat has reached its cost limit. Start a new chat to continue.".freeze

    def self.[](name) = Catalyst.config.catalyst_ai_limits.fetch(name)

    # conversation is the chat being used, for the per-chat cost limit; leave it out for requests outside a chat.
    def initialize(user, conversation = nil)
      @user = user
      @conversation = conversation
    end

    def message_error
      request_error(messages, :messages_per_minute, :messages_per_day) || chat_error
    end

    def transcription_error
      request_error(Catalyst::BotTranscription.where(user:), :transcriptions_per_minute, :transcriptions_per_day)
    end

    # Runs after the user's message is saved, so the message being answered is already counted.
    def reply_error
      limit = self.class[:messages_per_day]
      over_messages = limit && messages.where(created_at: 1.day.ago..).count > limit
      return DAILY_MESSAGE if over_messages || cost_reached?

      chat_error
    end

    private

    attr_reader :user, :conversation

    def chat_error
      limit = self.class[:cost_per_chat]
      return if limit.blank? || conversation.nil? || conversation.new_record?

      # Read from the database: the conversation's total is updated by each usage after it is saved.
      cost = Catalyst::BotConversation.where(id: conversation.id).pick(:total_cost_cents).to_d / 100
      CHAT_COST_MESSAGE if cost >= limit
    end

    def request_error(requests, minute_limit, day_limit)
      return DAILY_MESSAGE if reached?(requests, day_limit, 1.day) || cost_reached?

      RATE_MESSAGE if reached?(requests, minute_limit, 1.minute)
    end

    def reached?(requests, name, period)
      limit = self.class[name]
      limit.present? && requests.where(created_at: period.ago..).count >= limit
    end

    def cost_reached?
      limit = self.class[:cost_per_day]
      limit.present? && Catalyst::RubyLlmUsage.for_user(user).where(created_at: 1.day.ago..).sum(:total_cost) >= limit
    end

    def messages
      Catalyst::BotMessage.user.where(ct_bot_conversation: Catalyst::BotConversation.where(user:))
    end
  end
end
