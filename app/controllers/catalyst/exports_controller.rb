require "slim"
require "catalyst/version"
require "catalyst/engine"
require "catalyst/model"
require "catalyst/view_helpers"

module Catalyst
  class ExportsController < ApplicationController
    include Catalyst::RequiresAuthentication
    include Catalyst::ActionRunner

    before_action :set_current_user_permission

    def send_export_email
      run_action(Catalyst::Actions::Export, params)
    end

    private

    def set_current_user_permission = Catalyst::Authorization.load_permissions
  end
end
