module Catalyst
  module Actions
    class DashboardWidget < Base
      def call
        return head(:not_found) if model.blank?

        dashboard_action_name = params[:dashboard_action_name].presence || controller.action_name
        assign_instance_variable(:@current_action, Catalyst::Models::Action.find_by(model, name: dashboard_action_name))
        return head(:not_found) if current_action.blank?

        authorize_with_policy
        assign_instance_variable(:@ar_object, load_dashboard_records)
        widget = controller.send(:dashboard_widgets).find { |w| controller.send(:dashboard_widget_id, w) == params[:widget_id] }
        assign_instance_variable(:@widget, widget)
        return head(:not_found) unless widget

        respond(html: {partial: "/catalyst/main/dashboard_widget"})
      end
    end
  end
end
