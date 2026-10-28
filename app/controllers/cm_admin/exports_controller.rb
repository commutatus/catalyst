require "slim"
require "cm_admin/version"
require "cm_admin/engine"
require "cm_admin/model"
require "cm_admin/view_helpers"

module CmAdmin
  class ExportsController < ApplicationController
    include ApplicationHelper

    before_action :set_current_user_permission

    def send_export_email
      result = CmAdmin::Actions::Export.new(action: nil, ar_model: nil, params:, controller: self).call
      if result.error
        flash[:custom_action_error] = render_alert_flash(
          header: "Export Failed",
          body: "There was an error creating your export request. Please try again.",
          icon: "fa-solid fa-circle-xmark"
        )
      else
        file_export = result.file_export
        flash[:custom_action_success] = render_alert_flash(
          header: "Export Queued",
          body: "You'll receive the exported file in the File Exports tab and your email shortly.
          <a href='#{cm_admin.cm_show_ct_file_export_path(file_export)}'>View the File Export record.</a>",
          icon: "fa fa-check-circle"
        )
      end
      redirect_to request.referrer || cm_admin.cm_index_ct_file_export_path
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = CmAdmin::PermissionSet.for_role(Current.user.cm_role) if Current.user.cm_role.present?
    end
  end
end
