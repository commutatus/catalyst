module CmAdmin
  module OmniChannel
    class MessagesController < BaseController
      def create
        conversation = CmConversation.find(params[:conversation_id])
        result = MessageSender.new(user: Current.user, conversation: conversation, attributes: message_params).call
        respond_to do |format|
          format.json { render_send_result(result) }
          format.turbo_stream { render_send_stream(result, conversation: conversation) }
        end
      end

      def resend
        conversation = CmConversation.find(params[:conversation_id])
        message = conversation.cm_messages.find(params[:id])
        if message.outbound? && message.failed?
          message.update!(status: :queued, failed_at: nil, error_code: nil, failure_reason: nil)
          CmAdmin::OmniChannel::SendMessageJob.perform_later(message.id)
        end
        render_thread(conversation)
      end

      def edit
        conversation = CmConversation.find(params[:conversation_id])
        message = conversation.cm_messages.find(params[:id])
        draft = CmMessageDraft.new(to_identifiers: message.to_identifiers, subject: message.subject,
          body: message.body_html)
        render_thread(conversation, draft: draft)
      end

      private

      def render_thread(conversation, draft: nil)
        render partial: "cm_admin/omni_channel/inbox/thread",
          locals: thread_locals(conversation, draft: draft)
      end

      def message_params
        params.permit(:body, :body_text, :from_identifier, :to, :cc, :bcc,
          to: [], cc: [], bcc: [], attachments: [], attachment_signed_ids: [])
      end
    end
  end
end
