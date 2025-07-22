require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'

module CmAdmin
  class ExportsController < ApplicationController
    before_action :set_current_user_permission

    def send_export_email
      begin
        export_params = params.permit(:select_all, :class_name, :associated_class_name, :parent_id, :child_records,
                                      :action_name, :filters, columns: []).to_h
        associated_model_name = params[:associated_class_name].presence || params[:class_name]
        expires_at = DateTime.now + 1.day
        file_export = ::FileExport.create!(associated_model_name:, exported_by: Current.user, expires_at:, params: export_params)
        alert = CmAdmin::Models::Alert.new(
          header: 'Export Queued',
          body: "You'll receive the exported file in the File Exports tab and your email shortly. 
          <a href='#{cm_admin.cm_show_file_export_path(file_export)}'>View the File Export record.</a>"
        )
        flash[:custom_action_success] = render_to_string(partial: 'cm_admin/main/alert_banner', locals: { alert:, icon_class: 'fa fa-check-circle', alert_wrapper: true })
      rescue StandardError => e
        Airbrake.notify(e, { context: { params: params } })
        alert = CmAdmin::Models::Alert.new(
          header: 'Export Failed',
          body: 'There was an error creating your export request. Please try again.'
        )
        flash[:custom_action_error] = render_to_string(partial: 'cm_admin/main/alert_banner', locals: { alert:, icon_class: 'fa-solid fa-circle-xmark', alert_wrapper: true })
      end
      redirect_to request.referrer || cm_admin.cm_index_file_export_path
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    end
  end
end
