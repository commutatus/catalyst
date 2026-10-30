module CmAdmin
  module CtBotMessages
    class Create < CtBotConversations::Base
      def initialize(user:, conversation_id:, message_params:)
        super(user:)
        @conversation_id = conversation_id
        @message_params = message_params
      end

      def call
        conversation.ct_bot_messages.create(@message_params.merge(role: :user, status: :success))
        conversation
      end

      private

      def conversation
        @conversation ||= conversations.find(@conversation_id)
      end
    end
  end
end
