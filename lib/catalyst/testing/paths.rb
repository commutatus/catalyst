require "catalyst/testing/dsl"

module Catalyst
  module Testing
    module Paths
      module_function

      def member?(action) = action.path.to_s.include?(":id")

      def action(ct_model, action, record = nil)
        if member?(action) && record.nil?
          raise ArgumentError, "#{ct_model.name} action :#{action.name} is a member action: pass a record"
        end

        suffix = (action.path.presence || action.name).to_s.sub(":id", record_id(record)).delete_prefix("/")
        build(ct_model, suffix)
      end

      def modal(ct_model, action, record) = build(ct_model, record_id(record), "custom_action_modal", action.name)

      def row_actions(ct_model, record) = build(ct_model, record_id(record), "row_actions")

      def dashboard_widget(ct_model, action, widget_id) = build(ct_model, action.name, "widget", widget_id)

      def import_form(ct_model) = build(ct_model, "import")

      def access_denied = "#{Catalyst::Engine.mount_path}/access-denied"

      # Page requests are sent to the access-denied page; JSON, XHR and Turbo requests get a 403.
      def denied?(response)
        response.forbidden? || (response.redirect? && response.location.to_s.include?(access_denied))
      end

      def build(ct_model, *segments)
        [Catalyst::Engine.mount_path, ct_model.route_key, *segments].map(&:presence).compact.join("/")
      end

      def record_id(record) = record.respond_to?(:to_param) ? record.to_param.to_s : record.to_s
    end
  end
end
