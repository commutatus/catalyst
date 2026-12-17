module Catalyst
  module OmniChannel
    class ConversationsController < BaseController
      def index
        rows = ConversationList.rows(channel: params[:channel].presence, q: params[:q].presence, user: ::Current.user)
        render partial: "catalyst/omni_channel/inbox/conversation_list", locals: {rows: rows}
      end

      def show
        conversation = Catalyst::Conversation.find(params[:id])
        conversation.mark_read_for!(::Current.user)
        channel = params[:channel] || conversation.channel
        draft = Catalyst::MessageDraft.find_by(user: ::Current.user, channel: channel, conversation: conversation)
        render partial: "catalyst/omni_channel/inbox/thread",
          locals: thread_locals(conversation, draft: draft, channel: channel)
      end

      def mark_unread
        conversation = Catalyst::Conversation.find(params[:id])
        conversation.ct_conversation_reads.where(user_id: ::Current.user.id).destroy_all
        Broadcasts.list_updated
        render partial: "catalyst/omni_channel/inbox/thread", locals: thread_locals(conversation)
      end

      def create
        result = MessageSender.new(user: ::Current.user, attributes: message_params).call
        respond_to do |format|
          format.json { render_send_result(result) }
          format.turbo_stream { render_send_stream(result) }
        end
      end

      private

      def message_params
        permitted = params.permit(:channel, :subject, :body, :body_text, :from_identifier, :to, :cc, :bcc,
          :to_input, to: [], cc: [], bcc: [], attachments: [], attachment_signed_ids: [])
        permitted[:to] = (Array(permitted[:to]) + [permitted[:to_input]]).compact_blank
        permitted.except(:to_input)
      end
    end
  end
end
