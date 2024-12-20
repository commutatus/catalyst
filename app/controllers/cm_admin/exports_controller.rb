require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'

module CmAdmin
  class ExportsController < ApplicationController
    before_action :set_current_user_permission

    def send_export_email
      export_params = params.permit(:select_all, :class_name, :associated_class_name, :parent_id, :child_records,
                                    :action_name, :filters, columns: []).to_h
      associated_model_name = params[:associated_class_name].presence || params[:class_name]
      expires_at = DateTime.now + 1.day
      FileExport.create!(associated_model_name:, exported_by: Current.user, expires_at:, params: export_params)
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    end
  end
end
