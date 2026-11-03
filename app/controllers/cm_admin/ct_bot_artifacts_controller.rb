module CmAdmin
  class CtBotArtifactsController < ApplicationController
    include CatalystAgentAccess

    def answer
      conversation = CtBotArtifacts::Answer.call(
        user: Current.user, conversation_id: params[:ct_bot_conversation_id], id: params[:id],
        selected: params.permit(selected: [])[:selected]
      )
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end
  end
end
