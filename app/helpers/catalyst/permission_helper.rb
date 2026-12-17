module Catalyst
  module PermissionHelper
    # Used in Catalyst::Authorization.define_policies while creating policies.
    def has_access_to?(ar_model, action)
      find_permission_by(ar_model, action).present?
    end

    def find_permission_by(ar_model, action, scope = nil)
      Catalyst::Authorization.find_permission(ar_model.name, action.name, scope)
    end

    def ct_permission_scoped_records(model_class)
      permission = Catalyst::Current.user_permissions&.find_by(ar_model_name: model_class.name, action_name: "index")
      return model_class.all if permission.nil?

      Catalyst::Authorization.apply_permission_scope(model_class, permission)
    end
  end
end
