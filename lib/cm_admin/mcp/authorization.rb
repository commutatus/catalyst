module CmAdmin
  module Mcp
    class Authorization
      class << self
        def policy_scope(ar_model, action_name = :index)
          return ar_model.none unless ::Current.user.try(:cm_role)

          CmAdmin::Authorization.policy_scope(ar_model.name, action_name, ar_model, missing: :none)
        end

        def authorize!(ar_model, record_or_class, action_name)
          raise ::Pundit::NotAuthorizedError unless CmAdmin::Authorization.policy_class(ar_model.name)

          CmAdmin::Authorization.authorize!(ar_model.name, record_or_class, action_name)
        end
      end
    end
  end
end
