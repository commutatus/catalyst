module Catalyst
  class GlobalSearchController < ApplicationController
    include Catalyst::RequiresAuthentication
    include Pundit::Authorization
    include Catalyst::ActionRunner
    include Catalyst::ApplicationHelper
    include Catalyst::ViewHelpers

    helper Catalyst::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission

    def search
      run_action(Catalyst::Actions::GlobalSearch::Search, params)
    end

    private

    def set_current_user_permission = Catalyst::Authorization.load_permissions
  end
end
