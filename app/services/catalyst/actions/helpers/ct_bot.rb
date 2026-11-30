module Catalyst
  module Actions
    module Helpers
      module CtBot
        PER_PAGE = 20

        private

        def ct_bot_conversations
          ::Catalyst::BotConversation.where(user: ::Current.user)
        end

        def ct_bot_conversation
          @ct_bot_conversation ||= ct_bot_conversations.find(params[:ct_bot_conversation_id] || params[:id])
        end

        def ct_bot_message_params
          @ct_bot_message_params ||= params.require(:ct_bot_message)
            .permit(:content, attachments: [], ct_bot_transcription_ids: [])
        end

        def ct_bot_message_attributes
          ct_bot_message_params.except(:ct_bot_transcription_ids)
        end

        def link_ct_bot_transcriptions(message)
          transcription_ids = ct_bot_message_params[:ct_bot_transcription_ids]
          return if transcription_ids.blank? || !message.persisted?

          ::Catalyst::BotTranscription.where(user: ::Current.user, id: transcription_ids, ct_bot_message_id: nil)
            .update_all(ct_bot_conversation_id: message.ct_bot_conversation_id, ct_bot_message_id: message.id)
          message.ct_bot_conversation.refresh_total_cost!
        end
      end
    end
  end
end
