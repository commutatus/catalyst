module CmAdmin
  class GlobalSearchController < ApplicationController
    include Pundit::Authorization
    include CmAdmin::ActionRunner
    include CmAdmin::ApplicationHelper
    include CmAdmin::ViewHelpers

    helper CmAdmin::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission

    def search
      run_action(CmAdmin::Actions::GlobalSearch::Search, params)
    end

    private

    def set_current_user_permission = CmAdmin::Authorization.load_permissions
  end
end
