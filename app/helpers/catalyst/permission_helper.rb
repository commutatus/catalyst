module Catalyst
  module PermissionHelper
    # Used in Catalyst::Authorization.define_policies while creating policies.
    def has_access_to?(ar_model, action)
      find_permission_by(ar_model, action).present?
    end

    def find_permission_by(ar_model, action, scope = nil)
      Catalyst::Authorization.find_permission(ar_model.name, action.try(:permission_name).presence || action.name, scope)
    end

    def ct_permission_scoped_records(model_class)
      permissions = Catalyst::Current.user_permissions
      scope_name = permissions&.find_by(ar_model_name: model_class.name, action_name: "index")&.scope_name

      return model_class.all if scope_name.blank? || scope_name == "all"
      return model_class.all unless model_class.respond_to?(scope_name)

      model_class.public_send(scope_name)
    end
  end
end
