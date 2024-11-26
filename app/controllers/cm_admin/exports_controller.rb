require 'slim'
require 'cm_admin/version'
require 'cm_admin/engine'
require 'cm_admin/model'
require 'cm_admin/view_helpers'

module CmAdmin
  class ExportsController < ApplicationController
    before_action :set_current_user_permission

    def send_export_email
      uri = URI.parse("#{Rails.application.credentials[:be_url]}/cm_admin/download_export_file")
      expires_at = DateTime.now + 1.day
      export_params = params.permit(:select_all, :class_name, :associated_class_name, :parent_id, :child_records,
                                    :action_name, :filters, columns: []).to_h
      export_params[:expires_at] = expires_at
      uri.query = Rack::Utils.build_nested_query(export_params)
      model_name = params[:associated_class_name].presence || params[:class_name]
      ExportMailer.export_file(Current.user&.email, model_name.pluralize, uri.to_s, expires_at).deliver_later
    end

    def download_export_file
      return render html: 'link expired' if DateTime.parse(params[:expires_at]) < DateTime.now

      file_path = CmAdmin::Models::Export.generate_excel(params, helpers)
      send_file file_path, disposition: 'attachment'
    end

    private

    def set_current_user_permission
      CmCurrent.user_permissions = Current.user.cm_role.cm_permissions if Current.user.cm_role.present?
    end
  end
end
