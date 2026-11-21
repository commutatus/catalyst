require "cm_admin/testing/dsl"

module CmAdmin
  module Testing
    module Paths
      module_function

      def member?(action) = action.path.to_s.include?(":id")

      def action(cm_model, action, record = nil)
        if member?(action) && record.nil?
          raise ArgumentError, "#{cm_model.name} action :#{action.name} is a member action: pass a record"
        end

        suffix = (action.path.presence || action.name).to_s.sub(":id", record_id(record)).delete_prefix("/")
        build(cm_model, suffix)
      end

      def modal(cm_model, action, record) = build(cm_model, record_id(record), "custom_action_modal", action.name)

      def row_actions(cm_model, record) = build(cm_model, record_id(record), "row_actions")

      def dashboard_widget(cm_model, action, widget_id) = build(cm_model, action.name, "widget", widget_id)

      def import_form(cm_model) = build(cm_model, "import")

      def access_denied = "#{CmAdmin::Engine.mount_path}/access-denied"

      def build(cm_model, *segments)
        [CmAdmin::Engine.mount_path, cm_model.name.tableize, *segments].map(&:presence).compact.join("/")
      end

      def record_id(record) = record.respond_to?(:to_param) ? record.to_param.to_s : record.to_s
    end
  end
end
