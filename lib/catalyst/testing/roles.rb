require "catalyst/testing/dsl"

module Catalyst
  module Testing
    module Roles
      # update_permissions adds these itself when it is given :new or :edit.
      PAIRED_ACTIONS = %w[create update].freeze

      module_function

      # permissions is {Model => :all}, {Model => %i[index show]} or {Model => {index: :scope_name}}.
      def build(permissions)
        apply(Catalyst::Testing.create_role, permissions)
      end

      def apply(ct_role, permissions)
        grant(ct_role, permissions.to_h { |target, actions| permission_params(Dsl.model(target), actions) })
      end

      def grant(ct_role, params)
        # update_permissions returns nil when nothing changed, and false only when it rejects a scope.
        raise ArgumentError, ct_role.errors.full_messages.to_sentence if ct_role.update_permissions(params) == false

        ct_role.ct_permissions.reset
        ct_role
      end

      def permission_params(ct_model, actions)
        scoped = scoped_actions(ct_model, actions).to_h do |action_name, scope_name|
          action = Dsl.action(ct_model, action_name)
          [action.name, {"is_checked" => "1", "scope_name" => Dsl.policy_scope(ct_model, scope_name)}]
        end
        [ct_model.name, scoped]
      end

      def scoped_actions(ct_model, actions)
        return actions if actions.is_a?(Hash)

        names = (actions.to_s == "all") ? ct_model.available_actions.map(&:name) - PAIRED_ACTIONS : Array(actions)
        names.index_with { "all" }
      end
    end
  end
end
