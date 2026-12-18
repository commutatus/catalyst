module Catalyst
  module Actions
    class Create < Base
      def call
        set_audit_context(action_name: "create")
        ar_object = ar_model.new(resource_params)
        ar_object.assign_attributes(server_attributes)
        prepare_resource(ar_object)
        save_resource
      end
    end
  end
end
