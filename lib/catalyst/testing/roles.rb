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

      def apply(cm_role, permissions)
        cm_role.update_permissions(permissions.to_h { |target, actions| permission_params(Dsl.model(target), actions) })
        cm_role.cm_permissions.reset
        cm_role
      end

      def permission_params(cm_model, actions)
        scoped = scoped_actions(cm_model, actions).to_h do |action_name, scope_name|
          action = Dsl.action(cm_model, action_name)
          [action.name, {"is_checked" => "1", "scope_name" => Dsl.policy_scope(cm_model, scope_name)}]
        end
        [cm_model.name, scoped]
      end

      def scoped_actions(cm_model, actions)
        return actions if actions.is_a?(Hash)

        names = (actions.to_s == "all") ? cm_model.available_actions.map(&:name) - PAIRED_ACTIONS : Array(actions)
        names.index_with { "all" }
      end
    end
  end
end
