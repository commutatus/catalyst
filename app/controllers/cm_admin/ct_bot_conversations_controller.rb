module CmAdmin
  class CtBotConversationsController < ApplicationController
    include CatalystAgentAccess
    include ActionRunner

    helper ::LocalTimeHelper

    def index = run_action(CmAdmin::Actions::CtBotConversations::Index, params)

    def new = run_action(CmAdmin::Actions::CtBotConversations::New, params)

    def show = run_action(CmAdmin::Actions::CtBotConversations::Show, params)

    def create = run_action(CmAdmin::Actions::CtBotConversations::Create, params)

    def mark_read = run_action(CmAdmin::Actions::CtBotConversations::MarkRead, params)
  end
end
