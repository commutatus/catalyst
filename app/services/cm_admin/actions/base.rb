module CmAdmin
  module Actions
    class Base
      include Pagy::Backend
      include CmAdmin::RouteHelper
      include CmAdmin::BreadcrumbChainHelper
      include Helpers::ControllerContext
      include Helpers::Record
      include Helpers::Filtering
      include Helpers::Drawer
      include Helpers::PageView
      include Helpers::CtBot
      include ProgressiveFormHelpers

      Result = Struct.new(:ar_object, :redirect_url, :head, :formats)

      def initialize(action:, ar_model:, params:, controller:)
        @action = action
        @ar_model = ar_model
        @params = params
        @controller = controller
      end

      private

      attr_reader :action, :ar_model, :params, :controller, :pending_redirect

      def respond(**formats) = Result.new(ar_object:, formats:)

      def redirect(url) = Result.new(ar_object:, redirect_url: url)

      def head(status) = Result.new(head: status)

      def render_page
        return redirect(pending_redirect) if pending_redirect

        assign_instance_variable(:@alerts, current_action.alerts)
        respond(**yield)
      end

      def modal_alerts_format(alerts)
        alerts = alerts.map do |alert|
          status = (alert[:type] == :success) ? "successful" : "unsuccessful"
          alert.merge(header: alert[:header].presence || "#{action.formatted_name} was #{status}")
        end

        modal_form = action.display_type.in?(%i[modal form_modal]) && action.partial.blank?
        target = modal_form ? "[data-modal-alerts-for='#{action.name}']" : "[data-behaviour='action-alerts-container']"
        status = (alerts.any? { |alert| alert[:type] == :error }) ? :unprocessable_entity : :ok
        format = {
          stream: {
            action: :update_all,
            target:,
            partial: "/cm_admin/main/modal_alerts",
            locals: {alerts:}
          },
          status:
        }
        format[:flash_alerts] = alerts unless modal_form
        format
      end
    end
  end
end
