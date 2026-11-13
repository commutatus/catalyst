module CmAdmin
  module OmniChannel
    class ConversationsController < BaseController
      def index
        rows = ConversationList.rows(channel: params[:channel].presence, q: params[:q].presence)
        render partial: "cm_admin/omni_channel/inbox/conversation_list", locals: {rows: rows}
      end

      def show
        conversation = CmConversation.find(params[:id])
        conversation.mark_read!
        channel = params[:channel] || conversation.channel
        draft = CmMessageDraft.find_by(user: Current.user, channel: channel, conversation: conversation)
        render partial: "cm_admin/omni_channel/inbox/thread",
          locals: thread_locals(conversation, draft: draft, channel: channel)
      end

      def create
        result = MessageSender.new(user: Current.user, attributes: message_params).call
        respond_to do |format|
          format.json { render_send_result(result) }
          format.turbo_stream { render_send_stream(result) }
        end
      end

      private

      def message_params
        params.permit(:channel, :subject, :body, :body_text, :from_identifier, :to, :cc, :bcc,
          to: [], cc: [], bcc: [], attachments: [], attachment_signed_ids: [])
      end
    end
  end
end
