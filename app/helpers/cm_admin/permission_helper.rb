module CmAdmin
  module PermissionHelper
    # Used in model.rb while creating policies.
    def has_access_to?(ar_model, action)
      find_permission_by(ar_model, action).present?
    end

    def find_permission_by(ar_model, action, scope = nil)
      if scope.present?
        search_hash = { ar_model_name: ar_model.name, action_name: action.name }
        search_hash[:scope_name] = scope if scope.present?
        CmCurrent.user_permissions.find_by(search_hash)
      else
        CmCurrent.user_permissions.find_by(ar_model_name: ar_model.name, action_name: action.name)
      end
    end

    def cm_permission_scoped_records(model_class)
      permissions = Current.user&.cm_role&.cm_permissions
      scope_name = permissions&.find_by(ar_model_name: model_class.name, action_name: 'index')&.scope_name

      return model_class.all if scope_name.blank? || scope_name == 'all'
      return model_class.all unless model_class.respond_to?(scope_name)

      model_class.public_send(scope_name)
    end
  end
end
