module Catalyst
  class CtBotConversationsController < ApplicationController
    include Catalyst::RequiresAuthentication
    include CatalystAgentAccess
    include ActionRunner

    helper ::LocalTimeHelper

    def index = run_action(Catalyst::Actions::CtBotConversations::Index, params)

    def new = run_action(Catalyst::Actions::CtBotConversations::New, params)

    def show = run_action(Catalyst::Actions::CtBotConversations::Show, params)

    def create = run_action(Catalyst::Actions::CtBotConversations::Create, params)

    def mark_read = run_action(Catalyst::Actions::CtBotConversations::MarkRead, params)
  end
end
