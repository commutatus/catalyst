module CmAdmin
  module PermissionHelper
    # Used in CmAdmin::Authorization.define_policies while creating policies.
    def has_access_to?(ar_model, action)
      find_permission_by(ar_model, action).present?
    end

    def find_permission_by(ar_model, action, scope = nil)
      CmAdmin::Authorization.find_permission(ar_model.name, action.name, scope)
    end

    def cm_permission_scoped_records(model_class)
      permissions = CmCurrent.user_permissions
      scope_name = permissions&.find do |permission|
        permission.ar_model_name == model_class.name && permission.action_name == "index"
      end&.scope_name

      return model_class.all if scope_name.blank? || scope_name == "all"
      return model_class.all unless model_class.respond_to?(scope_name)

      model_class.public_send(scope_name)
    end
  end
end
