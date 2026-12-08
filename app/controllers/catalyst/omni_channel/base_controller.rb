module Catalyst
  module OmniChannel
    class BaseController < ApplicationController
      include Pundit::Authorization
      include ApplicationHelper

      helper Catalyst::OmniChannel::InboxHelper

      before_action :ensure_omni_channel_enabled!
      before_action :authenticate_omni_user!
      before_action :set_current_user_permission
      before_action :authorize_omni_conversation!

      private

      def ensure_omni_channel_enabled!
        head :not_found unless Catalyst.config.omni_channel.enabled
      end

      def authenticate_omni_user!
        return if ::Current.user.present?

        respond_to do |format|
          format.html { redirect_to root_path, alert: "Please sign in to continue." }
          format.json { head :unauthorized }
          format.turbo_stream { head :unauthorized }
        end
      end

      def set_current_user_permission
        Catalyst::Current.user_permissions = ::Current.user.ct_role.ct_permissions if ::Current.user&.ct_role.present?
      end

      # "index" gates reads, "show" gates sends, retries, edits and member
      # changes ("create"/"update" rows cannot be granted from the role screen).
      # Row-level permission scopes are not applied here yet.
      def authorize_omni_conversation!
        return if OmniChannel::Authorization.allowed?(required_permission_action)

        head :forbidden
      end

      def required_permission_action
        (request.get? || request.head?) ? "index" : "show"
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
            turbo_stream.replace("cm_thread", partial: "catalyst/omni_channel/inbox/thread",
              locals: thread_locals(conversation)),
            turbo_stream.replace("ct_conversation_rows",
              partial: "catalyst/omni_channel/inbox/conversation_rows",
              locals: {rows: ConversationList.rows(user: ::Current.user)})
          ]
        elsif conversation
          render turbo_stream: turbo_stream.replace("cm_thread",
            partial: "catalyst/omni_channel/inbox/thread",
            locals: thread_locals(conversation, draft: retry_draft).merge(error: result.error)),
            status: :unprocessable_entity
        else
          render turbo_stream: turbo_stream.update("cm_thread",
            partial: "catalyst/omni_channel/inbox/composer",
            locals: {conversation: nil, draft: retry_draft,
                     channel: params[:channel] || "email", error: result.error}),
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
        Catalyst::MessageDraft.new(to_identifiers: Array(params[:to]), subject: params[:subject], body: params[:body])
      end
    end
  end
end
