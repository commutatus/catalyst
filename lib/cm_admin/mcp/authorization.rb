module CmAdmin
  module Mcp
    class Authorization
      class << self
        def set_current_user_permission
          cm_role = ::Current.user.cm_role if ::Current.user.respond_to?(:cm_role)
          return unless cm_role.present?

          cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: 1.day) do
            cm_role.cm_permissions
          end
          ::CmCurrent.user_permissions = cm_permissions || []
        end

        def policy_scope(ar_model)
          scope_class_name = "CmAdmin::#{ar_model.name}PolicyIndexScope"
          scope_class = scope_class_name.constantize
          scope_class.new(::Current.user, ar_model).resolve
        rescue NameError
          ar_model.none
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
end
