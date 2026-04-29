module CmAdmin
  module Mcp
    # Mirrors cm-admin's existing permission pattern:
    #   - Reads use CmAdmin::{Model}PolicyIndexScope (the same scope used
    #     by the index/export actions, so MCP cannot leak rows the user
    #     would not otherwise see).
    #   - Per-record actions use CmAdmin::{Model}Policy via Pundit.authorize.
    # Falls back to all/no-op when policy classes are missing so models that
    # have not been wired up to Pundit still work.
    module Authorization
      module_function

      def policy_scope(ar_model)
        scope_class_name = "CmAdmin::#{ar_model.name}PolicyIndexScope"
        scope_class = scope_class_name.constantize
        scope_class.new(::Current.user, ar_model).resolve
      rescue NameError
        ar_model.all
      end

      def authorize!(ar_model, record_or_class, action)
        return unless defined?(::Pundit)

        policy_class_name = "CmAdmin::#{ar_model.name}Policy"
        policy_class = policy_class_name.constantize
        ::Pundit.authorize(::Current.user, record_or_class, :"#{action}?", policy_class: policy_class)
      rescue NameError
        nil
      end
    end
  end
end
