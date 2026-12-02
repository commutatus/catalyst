module Catalyst
  class CtBotChannel < ActionCable::Channel::Base
    class << self
      def broadcasting_for_conversation(conversation_id)
        "catalyst:ct_bot_conversation:#{conversation_id}"
      end

      def signed_stream(conversation)
        verifier.generate(conversation.id, expires_in: 24.hours)
      end

      def verifier
        Rails.application.message_verifier("catalyst/ct_bot_channel")
      end
    end

    def subscribed
      conversation_id = self.class.verifier.verified(params[:stream])
      conversation_id ? stream_from(self.class.broadcasting_for_conversation(conversation_id)) : reject
    end
  end
end
