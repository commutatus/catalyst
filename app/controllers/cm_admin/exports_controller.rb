require "slim"
require "cm_admin/version"
require "cm_admin/engine"
require "cm_admin/model"
require "cm_admin/view_helpers"

module CmAdmin
  class ExportsController < ApplicationController
    include CmAdmin::ActionRunner

    before_action :set_current_user_permission

    def send_export_email
      run_action(CmAdmin::Actions::Exports::SendEmail, params)
    end

    private

    def set_current_user_permission = CmAdmin::Authorization.load_permissions
  end
end
