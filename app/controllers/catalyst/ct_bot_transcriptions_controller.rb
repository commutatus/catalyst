module Catalyst
  class CtBotTranscriptionsController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    def create = run_action(Catalyst::Actions::CtBotTranscriptions::Create, params)
  end
end
