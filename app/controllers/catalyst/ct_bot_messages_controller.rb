module Catalyst
  class CtBotMessagesController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    helper ::LocalTimeHelper

    def create = run_action(Catalyst::Actions::CtBotMessages::Create, params)
  end
end
