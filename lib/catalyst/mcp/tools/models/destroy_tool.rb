module Catalyst
  module Mcp
    module Tools
      module Models
        # Deletes one record. Never on by default: a model opts in with `mcp_actions only: [..., :destroy]`. The record
        # is found inside the destroy permission scope and removed with `destroy`, so the model's own callbacks
        # (dependent associations, before_destroy guards) decide whether it can go.
        class DestroyTool < Base
          action_suffix "destroy"

          class << self
            def available_for?(ct_model) = ::Catalyst::Models::Action.find_by(ct_model, name: "destroy").present?

            def configure(tool)
              tool.description tool_description(tool.ct_model)
              tool.input_schema input_schema_hash
              tool.annotations DESTRUCTIVE_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::Catalyst::Current.action_type = "default#{Mcp::AUDIT_MARKER}"
              ::Catalyst::Current.action_name = "destroy"

              policy_scope = Catalyst::Authorization.policy_scope(model.name, :destroy, missing: :none)
              record = Catalyst::Authorization.find_record(policy_scope, args["id"])
              Catalyst::Authorization.authorize!(model.name, record, :destroy, missing: :deny)
              record.destroy!
              {deleted: {id: record.id}}
            end

            private

            def input_schema_hash
              {
                type: "object",
                properties: {id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CT-123")'}},
                required: ["id"]
              }
            end

            def tool_description(ct_model)
              "Delete a #{ct_model.name} by ID. This cannot be undone. #{ct_model.name} is defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
