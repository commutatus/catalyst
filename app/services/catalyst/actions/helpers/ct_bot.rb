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

        def ct_bot_chat_locals(conversation)
          return {conversation: nil, messages: [], pagy: nil} if conversation.nil?

          messages = conversation.ct_bot_messages.visible.with_rich_text_content.with_attached_attachments
            .includes(:ct_bot_artifacts).reorder(created_at: :desc, id: :desc)
          pagy, messages = pagy(:offset, messages, limit: PER_PAGE)
          {conversation:, messages: messages.reverse, pagy:}
        end

        # Shows the chat again with the reason and the typed text, so the user can fix the message and resend it.
        def respond_with_rejected_message(message, conversation: nil)
          conversation = ct_bot_conversations.find(conversation.id) if conversation
          respond(html: {partial: "catalyst/chat_widget/chat", status: :unprocessable_content,
                         locals: {**ct_bot_chat_locals(conversation), error: message.errors.full_messages.to_sentence,
                                                                      draft: ct_bot_message_attributes[:content]}})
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
