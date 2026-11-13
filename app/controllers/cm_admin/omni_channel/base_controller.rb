module CmAdmin
  module OmniChannel
    class BaseController < ApplicationController
      include Pundit::Authorization
      include ApplicationHelper
      helper CmAdmin::OmniChannel::InboxHelper

      before_action :set_current_user_permission

      private

      def set_current_user_permission
        CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user&.cm_role.present?
      end

      def render_send_result(result)
        if result.success?
          render json: {conversation_id: result.conversation.id, message_id: result.message.id}, status: :created
        else
          render json: {error: result.error}, status: :unprocessable_entity
        end
      end

      def render_send_stream(result, conversation: nil)
        if result.success?
          conversation = result.conversation
          render turbo_stream: [
            turbo_stream.replace("cm_thread", partial: "cm_admin/omni_channel/inbox/thread",
              locals: thread_locals(conversation)),
            turbo_stream.replace("cm_conversation_rows",
              partial: "cm_admin/omni_channel/inbox/conversation_rows",
              locals: {rows: ConversationList.rows})
          ]
        else
          render turbo_stream: turbo_stream.update("cm_thread",
            partial: "cm_admin/omni_channel/inbox/composer",
            locals: {conversation: conversation, draft: retry_draft,
                     channel: conversation&.channel || params[:channel] || :email, error: result.error}),
            status: :unprocessable_entity
        end
      end

      def thread_locals(conversation, draft: nil, channel: nil)
        channel ||= conversation.channel
        {conversation: conversation,
         messages: conversation.thread_messages(channel),
         draft: draft, channel: channel}
      end

      def retry_draft
        CmMessageDraft.new(to_identifiers: Array(params[:to]), subject: params[:subject], body: params[:body])
      end
    end
  end
end
