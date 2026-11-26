module Catalyst
  module Actions
    module CtBotArtifacts
      class Confirm < Actions::Base
        def call
          artifact = ct_bot_conversation.ct_bot_artifacts.confirmation.find(params[:id])
          artifact.decide!(params[:decision] == "confirm") if params[:decision].in?(%w[confirm cancel])
          respond(html: {redirect_to: catalyst.ct_bot_conversation_path(ct_bot_conversation), status: :see_other})
        end
      end
    end
  end
end
