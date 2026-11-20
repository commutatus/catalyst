module CmAdmin
  class CtBotMessagesController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    def create = run_action(CmAdmin::Actions::CtBotMessages::Create, params)
  end
end
