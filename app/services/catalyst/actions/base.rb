module Catalyst
  module Actions
    class Base
      include Pagy::Backend
      include Catalyst::RouteHelper
      include Catalyst::BreadcrumbChainHelper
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

      def helpers = ActionController::Base.helpers

      def error_list(messages)
        helpers.content_tag(:ul, helpers.safe_join(messages.map { |message| helpers.content_tag(:li, message) }))
      end

      def head(status) = Result.new(head: status)

      def render_page
        return redirect(pending_redirect) if pending_redirect

        assign_instance_variable(:@alerts, current_action.alerts)
        respond(**yield)
      end

      # Published after a custom or bulk action has run, so specs and host apps can observe the outcome
      # that the response only shows as a flash or modal alert. errors is a list of {ids:, message:}, with
      # the exception: when the block raised one.
      def notify_action(succeeded_ids: [], failed_ids: [], errors: [])
        ActiveSupport::Notifications.instrument(
          Catalyst::ACTION_NOTIFICATION,
          model: model.name, action: action.name, action_type: action.action_type.to_s,
          succeeded_ids:, failed_ids:, errors:
        )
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
            partial: "/catalyst/main/modal_alerts",
            locals: {alerts:}
          },
          status:
        }
        format[:flash_alerts] = alerts unless modal_form
        format
      end

      # The success_message and error_message lambdas return an alert Hash {header:, body:, icon:};
      # a plain String is accepted as the body, so the easy host-app mistake cannot 500 the action.
      def alert_hash(message, dsl_name)
        return nil if message.blank?
        return message if message.is_a?(Hash)
        return {body: message} if message.is_a?(String)

        raise ArgumentError,
          "#{action.formatted_name} #{dsl_name} must return a Hash like {header:, body:, icon:} or a String, got #{message.class}"
      end
    end
  end
end
