module Catalyst
  module Capabilities
    class Registry
      def self.for_model(ct_model)
        return {} unless ct_model.mcp_enabled?

        operations = (ModelOperations::OPERATIONS + ["aggregate"]) & ct_model.available_mcp_actions.map(&:to_s)
        operations.filter_map do |operation|
          next if operation == "create" && (!ct_model.find_action("create") || !Mcp::FormInput.for_new_action(ct_model).any_input?)
          next if operation == "update" && (!ct_model.find_action("update") || !Mcp::FormInput.for_edit_action(ct_model).any_input?)

          service = (operation == "aggregate") ? Aggregate.new(ct_model) : ModelOperations.new(ct_model, operation:)
          [operation, service]
        end.to_h.merge(
          ct_model.mcp_exposable_actions.filter_map do |action|
            next unless action.workflow_compatible?
            next unless ct_model.available_mcp_actions.include?(action.name.to_sym)

            service = (action.action_type.to_s == "bulk_action") ? BulkAction : CustomAction
            [action.name.to_s, service.new(ct_model, action)]
          end.to_h
        )
      end
    end
  end
end
