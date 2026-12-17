module Catalyst
  module Actions
    class Update < Base
      def call
        set_audit_context(action_name: "update")
        ar_object = fetch_ar_object(reachable_records, params[:id], action_name: controller.action_name)
        Catalyst::Authorization.ensure_offered!(action, ar_object)
        ar_object.assign_attributes(resource_params)
        prepare_resource(ar_object)
        save_resource
      end
    end
  end
end
