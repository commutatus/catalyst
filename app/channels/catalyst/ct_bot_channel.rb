module Catalyst
  class CtBotChannel < ActionCable::Channel::Base
    include UserBoundStream

    class << self
      def broadcasting_for_conversation(conversation_id)
        "catalyst:ct_bot_conversation:#{conversation_id}"
      end

      def signed_stream(conversation)
        sign_stream(conversation.user_id, conversation_id: conversation.id)
      end
    end

    def subscribed
      data = stream_data
      conversation = Catalyst::BotConversation.find_by(id: data[:conversation_id], user_id: data[:user_id]) if data
      conversation ? stream_from(self.class.broadcasting_for_conversation(conversation.id)) : reject
    end
  end
end
