module CmAdmin
  class CtBotMessagesController < ApplicationController
    before_action :ensure_ai_assistant_enabled

    def create
      conversation = ::CtBotConversation.where(user: Current.user).find(params[:ct_bot_conversation_id])
      message_params = params.require(:ct_bot_message).permit(:content, files: [])
      conversation.ct_bot_messages.create(message_params.merge(role: :user, status: :success))
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end

    private

    def ensure_ai_assistant_enabled
      head :not_found unless Current.user&.cm_role&.ai_assistant_enabled?
    end
  end
end
