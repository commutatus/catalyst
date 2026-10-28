module CmAdmin
  # Central allowlist and resolver for permission scopes.
  #
  # Permission rows are written from HTTP parameters and spreadsheets, so a
  # `scope_name` can never be trusted. Every scope is checked against the
  # model's declared `policy_scopes` before it is dispatched, and anything
  # unknown or forbidden resolves to an empty relation instead of `all`.
  module PermissionScopes
    # Scope names are Ruby method names on the model class. Restricting them to
    # this format already blocks constants, operators, and method calls with
    # arguments (for example `delete_all` is a valid format but is rejected by
    # the explicit deny-list below).
    SCOPE_NAME_FORMAT = /\A[a-z][a-z0-9_]*\z/

    # Actions whose permission scope is resolved against a different model
    # (rich text templates are resolved against `CmPrompt`), and which support
    # dynamic `*_only` category scopes.
    DYNAMIC_SCOPE_ACTIONS = %w[rich_text_templates].freeze

    module_function

    def normalize(scope_name)
      scope_name.to_s.strip
    end

    def forbidden?(scope_name)
      CmAdmin::Model::FORBIDDEN_PERMISSION_SCOPES.include?(normalize(scope_name))
    end

    def valid_format?(scope_name)
      normalize(scope_name).match?(SCOPE_NAME_FORMAT)
    end

    # Returns true when the scope can be dispatched for the given model/action.
    #
    # `all` is always allowed because it is the built-in full-access scope.
    # Everything else must either be declared in `policy_scopes` (including
    # the associated model's scopes for tab actions) or be one of the explicit
    # dynamic scopes.
    def allowed?(scope_name, model: nil, action_name: nil)
      name = normalize(scope_name)
      return false if name.blank?
      return false if forbidden?(name)
      return false unless valid_format?(name)
      return true if name == "all"
      return true if model.present? && declared_scope?(model, name, action_name)

      dynamic_scope?(name, action_name)
    end

    # Resolve a permission scope against an ActiveRecord model or relation.
    #
    # A missing permission, a blank scope, an unknown scope, or a forbidden
    # scope all resolve to `scope.none`. This is intentionally fail-closed.
    def resolve(scope, permission, model: nil, action_name: nil)
      return scope.none if permission.blank?

      name = normalize(permission.scope_name)
      return scope.none unless allowed?(name, model:, action_name:)
      return scope.all if name == "all"
      return scope.none unless scope.respond_to?(name)

      scope.public_send(name)
    end

    def declared_scope?(model, name, action_name)
      return false unless model.respond_to?(:allowed_permission_scopes)

      model.allowed_permission_scopes(action_name).include?(name)
    end

    def dynamic_scope?(name, action_name)
      DYNAMIC_SCOPE_ACTIONS.include?(action_name.to_s) && name.end_with?("_only")
    end
    private_class_method :declared_scope?, :dynamic_scope?
  end
end
