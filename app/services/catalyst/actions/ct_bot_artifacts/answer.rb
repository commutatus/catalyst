module Catalyst
  module Actions
    module CtBotArtifacts
      class Answer < Actions::Base
        def call
          ct_bot_conversation.ct_bot_artifacts.question.find(params[:id]).answer!(answers)
          respond(html: {redirect_to: catalyst.ct_bot_conversation_path(ct_bot_conversation), status: :see_other})
        end

        private

        def answers = params.permit(answers: [:text, selected: []]).fetch(:answers, {}).values
      end
    end
  end
end
