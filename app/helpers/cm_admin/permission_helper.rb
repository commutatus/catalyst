module CmAdmin
  module PermissionHelper
    # Used in model.rb while creating policies.
    def has_access_to?(ar_model, action)
      find_permission_by(ar_model, action).present?
    end

    def find_permission_by(ar_model, action, scope = nil)
      search_hash = {
        ar_model_name: ar_model.respond_to?(:name) ? ar_model.name : ar_model.to_s,
        action_name: action.respond_to?(:name) ? action.name : action.to_s
      }
      search_hash[:scope_name] = scope if scope.present?

      CmAdmin::PermissionSet.wrap(CmCurrent.user_permissions).find_by(search_hash)
    end

    def cm_permission_scoped_records(model_class)
      model_name = model_class.respond_to?(:name) ? model_class.name : model_class.to_s
      permission = find_permission_by(model_class, "index")
      model = CmAdmin::Model.find_by(name: model_name)

      CmAdmin::PermissionScopes.resolve(model_class, permission, model:, action_name: "index")
    end
  end
end
