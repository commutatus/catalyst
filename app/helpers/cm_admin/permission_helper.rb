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
  end
end
