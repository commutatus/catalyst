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
        controller.send(:prepare_progressive_form)
      end

      def redirect_to_saved_step?
        controller.send(:redirect_to_saved_step?)
      end
    end
  end
end
