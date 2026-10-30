module CmAdmin
  module CtBotMessages
    class Create < CtBotConversations::Base
      def initialize(user:, conversation_id:, message_params:)
        super(user:)
        @conversation_id = conversation_id
        @transcription_ids = message_params[:ct_bot_transcription_ids]
        @message_params = message_params.except(:ct_bot_transcription_ids)
      end

      def call
        message = conversation.ct_bot_messages.create(@message_params.merge(role: :user, status: :success))
        link_transcriptions(message, @transcription_ids)
        conversation
      end

      private

      def conversation
        @conversation ||= conversations.find(@conversation_id)
      end
    end
  end
end
