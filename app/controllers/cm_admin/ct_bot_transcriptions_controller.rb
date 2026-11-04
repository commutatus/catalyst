module CmAdmin
  class CtBotTranscriptionsController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    def create = run_action(CmAdmin::Actions::CtBotTranscriptions::Create, params)
  end
end
