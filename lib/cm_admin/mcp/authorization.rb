module CmAdmin
  module Mcp
    class Authorization
      class << self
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
