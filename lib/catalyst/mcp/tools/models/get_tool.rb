module Catalyst
  module Mcp
    module Tools
      module Models
        class GetTool < Base
          action_suffix "get"

          class << self
            def permission_action = "show"

            def configure(tool)
              tool.description tool_description(tool.cm_model)
              tool.input_schema input_schema_hash
              tool.output_schema ToolSchema.show_output_schema(tool.cm_model)
            end

            def perform(args, _server_context)
              policy_scope = Catalyst::Authorization.policy_scope(model.name, :index, missing: :none)
              record = Catalyst::Authorization.find_record(policy_scope, args["id"])
              Catalyst::Authorization.authorize!(model.name, record, :show, missing: :deny)
              RecordSerializer.show(record, cm_model)
            end

            private

            def input_schema_hash
              {
                type: "object",
                properties: {
                  id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CMAD-123")'}
                },
                required: ["id"]
              }
            end

            def tool_description(cm_model)
              "Get a single #{cm_model.name} by a unique identifier like it's ID. " \
                "#{cm_model.name} is defined as #{cm_model.description}"
            end
          end
        end
      end
    end
  end
end
