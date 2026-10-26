module CmAdmin
  class CtBotArtifactsController < ApplicationController
    before_action :ensure_ai_assistant_enabled

    def answer
      conversation = ::CtBotConversation.where(user: Current.user).find(params[:ct_bot_conversation_id])
      conversation.ct_bot_artifacts.question.find(params[:id]).answer!(params.permit(selected: [])[:selected])
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end

    private

    def ensure_ai_assistant_enabled
      head :not_found unless Current.user&.cm_role&.ai_assistant_enabled?
    end
  end
end
