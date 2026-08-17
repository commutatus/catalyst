module CmAdmin
  module Actions
    class Base
      Result = Struct.new(:ar_object, :redirect_url, :success, :error_message, :progressive, keyword_init: true)

      def initialize(action:, ar_model:, params:, controller:)
        @action = action
        @ar_model = ar_model
        @params = params
        @controller = controller
      end

      private

      attr_reader :action, :ar_model, :params, :controller

      def form_service
        controller.form_service
      end

      def fetch_ar_object(id)
        controller.send(:fetch_ar_object, ar_model, id)
      end

      def resource_params
        controller.send(:resource_params, params)
      end

      def model
        controller.instance_variable_get(:@model)
      end

      def filter_redirect(applied_filter_params)
        return unless applied_filter_params.present? && params[:filters].blank? && params[:clear_filters].blank? && !controller.request.xhr?

        "#{controller.request.path}?#{{ filters: applied_filter_params }.to_query}"
      end

      def prepare_resource(ar_object)
        controller.instance_variable_set(:@ar_object, ar_object)
        controller.send(:resource_identifier)
        ar_object
      end

      def prepare_progressive_form
        return unless form_service.progressive_form?

        if params[:step].present?
          form_service.save_progressive_step_index(params[:step].to_i)
          form_service.clear_state if params[:step].to_i.zero?
        elsif form_service.saved_progressive_step_index.blank?
          form_service.clear_state
        end
      end

      def redirect_to_saved_step?
        form_service.progressive_form? && params[:step].blank? && form_service.saved_progressive_step_index.present?
      end
    end
  end
end
