module CmAdmin
  module Actions
    module CtBotArtifacts
      class Answer < Actions::Base
        def call
          ct_bot_conversation.ct_bot_artifacts.question.find(params[:id]).answer!(selected)
          respond(html: {redirect_to: cm_admin.ct_bot_conversation_path(ct_bot_conversation), status: :see_other})
        end

        private

        def selected = params.permit(selected: [])[:selected]
      end
    end
  end
end
