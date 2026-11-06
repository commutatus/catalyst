module CmAdmin
  module Actions
    class Create < Base
      def call
        set_audit_context(action_name: "create")
        ar_object = ar_model.new(resource_params)
        ensure_within_permission_scope(ar_object)
        prepare_resource(ar_object)
        save_resource
      end
    end
  end
end
