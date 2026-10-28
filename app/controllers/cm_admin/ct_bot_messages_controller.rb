module CmAdmin
  class CtBotMessagesController < ApplicationController
    before_action :ensure_catalyst_ai_enabled

    def create
      conversation = ::CtBotConversation.where(user: Current.user).find(params[:ct_bot_conversation_id])
      message_params = params.require(:ct_bot_message).permit(:content, files: [])
      message = conversation.ct_bot_messages.create(message_params.merge(role: :user, status: :success))
      flash[:alert] = message.errors.full_messages.to_sentence unless message.persisted?
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end

    private

    def ensure_catalyst_ai_enabled
      head :not_found unless Current.user&.cm_role&.catalyst_ai_enabled?
    end
  end
end
