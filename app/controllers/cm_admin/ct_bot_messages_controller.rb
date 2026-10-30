module CmAdmin
  class CtBotMessagesController < ApplicationController
    include CatalystAgentAccess

    def create
      conversation = CtBotMessages::Create.call(
        user: Current.user, conversation_id: params[:ct_bot_conversation_id], message_params:
      )
      redirect_to ct_bot_conversation_path(conversation), status: :see_other
    end

    private

    def message_params
      params.require(:ct_bot_message).permit(:content, files: [], ct_bot_transcription_ids: [])
    end
  end
end
