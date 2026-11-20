module CmAdmin
  module OmniChannel
    class BaseController < ApplicationController
      include Pundit::Authorization
      include ApplicationHelper
      helper CmAdmin::OmniChannel::InboxHelper

      before_action :authenticate_omni_user!
      before_action :set_current_user_permission
      before_action :authorize_omni_conversation!

      private

      def authenticate_omni_user!
        return if Current.user.present?

        respond_to do |format|
          format.html { redirect_to root_path, alert: "Please sign in to continue." }
          format.json { head :unauthorized }
          format.turbo_stream { head :unauthorized }
        end
      end

      def set_current_user_permission
        CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user&.cm_role.present?
      end

      # Conversation-scoped access. With no permission model configured, any
      # authenticated admin user may use the inbox. When
      # CmAdmin.config.omni_channel.permission_model is set (e.g. "Contact"),
      # the current user needs a cm_permission row for that model — "show"
      # for reads, "create"/"update" for sends, retries, edits and member
      # changes. Row-level permission scopes are not applied here yet.
      def authorize_omni_conversation!
        conversation = omni_conversation
        return if conversation.blank?

        klass = CmAdmin.config.omni_channel.permission_model.to_s.safe_constantize
        return if klass.blank?
        return if CmCurrent.user_permissions.find_by(ar_model_name: klass.name, action_name: required_permission_action)

        head :forbidden
      end

      def omni_conversation
        identifier = params[:conversation_id] || params[:id]
        @omni_conversation ||= identifier ? CtConversation.find_by(id: identifier) : nil
      end

      def required_permission_action
        return "show" if request.get? || request.head?

        (controller_name.in?(%w[conversations messages]) && params[:action] == "create") ? "create" : "update"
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
            turbo_stream.replace("ct_conversation_rows",
              partial: "cm_admin/omni_channel/inbox/conversation_rows",
              locals: {rows: ConversationList.rows(user: Current.user)})
          ]
        else
          render turbo_stream: turbo_stream.update("cm_thread",
            partial: "cm_admin/omni_channel/inbox/composer",
            locals: {conversation: conversation, draft: retry_draft,
                     channel: conversation&.channel || params[:channel] || 'email', error: result.error}),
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
        CtMessageDraft.new(to_identifiers: Array(params[:to]), subject: params[:subject], body: params[:body])
      end
    end
  end
end
