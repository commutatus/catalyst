module CmAdmin
  class CtBotMessagesController < ApplicationController
    def create
      conversation = ::CtBotConversation.where(user: Current.user).find(params[:ct_bot_conversation_id])
      message_params = params.require(:ct_bot_message).permit(:content, files: [])
      conversation.ct_bot_messages.create(message_params.merge(role: :user, status: :success))
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end
  end
end
