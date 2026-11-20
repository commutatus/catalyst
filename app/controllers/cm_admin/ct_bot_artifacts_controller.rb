module CmAdmin
  class CtBotArtifactsController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    def answer = run_action(CmAdmin::Actions::CtBotArtifacts::Answer, params)

    def confirm = run_action(CmAdmin::Actions::CtBotArtifacts::Confirm, params)
  end
end
