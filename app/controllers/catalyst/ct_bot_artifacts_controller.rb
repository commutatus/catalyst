module Catalyst
  class CtBotArtifactsController < ApplicationController
    include Catalyst::RequiresAuthentication
    include CatalystAgentAccess
    include ActionRunner

    def answer = run_action(Catalyst::Actions::CtBotArtifacts::Answer, params)

    def confirm = run_action(Catalyst::Actions::CtBotArtifacts::Confirm, params)
  end
end
