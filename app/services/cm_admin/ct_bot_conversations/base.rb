module CmAdmin
  module CtBotConversations
    class Base
      def self.call(**)
        new(**).call
      end

      def initialize(user:)
        @user = user
      end

      private

      attr_reader :user

      def conversations
        ::CtBotConversation.where(user:)
      end

      def link_transcriptions(message, transcription_ids)
        return if transcription_ids.blank? || !message.persisted?

        ::CtBotTranscription.where(user:, id: transcription_ids, ct_bot_message_id: nil)
          .update_all(ct_bot_conversation_id: message.ct_bot_conversation_id, ct_bot_message_id: message.id)
        message.ct_bot_conversation.refresh_total_cost!
      end
    end
  end
end
