module Catalyst
  module Actions
    module Helpers
      module ControllerContext
        private

        def model = controller.instance_variable_get(:@model)

        def current_action = controller.instance_variable_get(:@current_action)

        def ctrl_action = controller.instance_variable_get(:@action)

        def ar_object = controller.instance_variable_get(:@ar_object)

        def associated_model = controller.instance_variable_get(:@associated_model)

        def associated_ar_object = controller.instance_variable_get(:@associated_ar_object)

        def applied_filter_params = controller.instance_variable_get(:@applied_filter_params)

        def current_ct_page_view = controller.instance_variable_get(:@current_ct_page_view)

        def session = controller.session

        def request = controller.request

        def flash = controller.flash

        def cm_admin = controller.send(:catalyst)

        def turbo_frame_request? = controller.send(:turbo_frame_request?)

        def assign_instance_variable(name, value) = controller.instance_variable_set(name, value)

        def set_audit_context(action_name:, action_type: "default")
          Catalyst::Current.action_type = action_type
          Catalyst::Current.action_name = action_name
        end
      end
    end
  end
end
