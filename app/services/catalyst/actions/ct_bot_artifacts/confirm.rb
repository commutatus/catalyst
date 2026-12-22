module Catalyst
  module Actions
    module CtBotArtifacts
      class Confirm < Actions::Base
        def call
          artifact = ct_bot_conversation.ct_bot_artifacts.confirmation.find(params[:id])
          artifact.decide!(decisions(artifact))
          respond(html: {redirect_to: catalyst.ct_bot_conversation_path(ct_bot_conversation), status: :see_other})
        end

        private

        def decisions(artifact)
          calls = artifact.tool_calls
          return false if params[:decision] == "cancel"
          return true if calls.one? && params[:decision] == "confirm"

          submitted = params.permit(decisions: {}).to_h.fetch("decisions", {})
          submitted.slice(*calls.pluck("id")).transform_values { |value| {"confirm" => true, "cancel" => false}[value] }
        end
      end
    end
  end
end
