module CmAdmin
  class CtBotConversationsController < ApplicationController
    include Pagy::Backend

    before_action :ensure_ai_assistant_enabled

    helper ::LocalTimeHelper

    PER_PAGE = 20

    def index
      pagy, conversations = pagy(
        user_conversations.includes(ct_bot_messages: :rich_text_content).order(updated_at: :desc),
        items: PER_PAGE
      )
      back_path = if params[:conversation_id].present?
                    ct_bot_conversation_path(params[:conversation_id])
                  else
                    new_ct_bot_conversation_path
                  end
      render partial: 'cm_admin/chat_widget/history', locals: { conversations:, pagy:, back_path: }
    end

    def new
      render partial: 'cm_admin/chat_widget/chat', locals: { conversation: nil, messages: [], pagy: nil }
    end

    def show
      conversation = user_conversations.find(params[:id])
      pagy, messages = pagy(
        conversation.ct_bot_messages.with_rich_text_content.with_attached_files
                    .includes(:ct_bot_artifacts).order(created_at: :desc),
        items: PER_PAGE
      )
      render partial: 'cm_admin/chat_widget/chat', locals: { conversation:, messages: messages.reverse, pagy: }
    end

    def create
      message_params = params.require(:ct_bot_message).permit(:content, files: [])
      title = helpers.strip_tags(message_params[:content]).to_s.squish.presence ||
              Array(message_params[:files]).map(&:original_filename).join(', ')
      conversation = user_conversations.new(title: title.truncate(200))
      conversation.ct_bot_messages.build(role: :assistant, status: :success, content: ::CtBotConversation.greeting)
      conversation.ct_bot_messages.build(message_params.merge(role: :user, status: :success))

      if conversation.save
        redirect_to ct_bot_conversation_path(conversation), status: :see_other
      else
        redirect_to new_ct_bot_conversation_path, status: :see_other
      end
    end

    def mark_read
      user_conversations.find(params[:id]).ct_bot_messages.unread.update_all(read: true)
      head :no_content
    end

    private

    def ensure_ai_assistant_enabled
      head :not_found unless Current.user&.cm_role&.ai_assistant_enabled?
    end

    def user_conversations
      ::CtBotConversation.where(user: Current.user)
    end
  end
end
