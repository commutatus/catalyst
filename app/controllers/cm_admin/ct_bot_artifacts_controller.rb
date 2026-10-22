module CmAdmin
  class CtBotArtifactsController < ApplicationController
    def answer
      conversation = ::CtBotConversation.where(user: Current.user).find(params[:ct_bot_conversation_id])
      conversation.ct_bot_artifacts.question.find(params[:id]).answer!(params.permit(selected: [])[:selected])
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end
  end
end
