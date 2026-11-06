module CmAdmin
  module Mcp
    module Tools
      module Models
        class GetTool < Base
          action_suffix "get"

          class << self
            def configure(tool)
              tool.description tool_description(tool.cm_model)
              tool.input_schema input_schema_hash
              tool.output_schema output_schema_hash(tool.cm_model)
            end

            def perform(args, _server_context)
              policy_scope = Authorization.policy_scope(model)
              record = find_record(policy_scope, args["id"])
              Authorization.authorize!(model, record, :show)
              RecordSerializer.show(record, cm_model)
            end

            private

            def find_record(scope, id)
              if model.respond_to?(:friendly)
                scope.friendly.find(id)
              elsif model.column_names.include?("formatted_id") && !id.to_s.match?(/\A\d+\z/)
                scope.find_by!(formatted_id: id)
              else
                scope.find(id)
              end
            end

            def input_schema_hash
              {
                type: "object",
                properties: {
                  id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CMAD-123")'}
                },
                required: ["id"]
              }
            end

            def output_schema_hash(cm_model)
              properties = ToolSchema.show_properties(cm_model)
              properties["nested_fields"] = {type: "object", description: "Nested field data"}
              {type: "object", properties: properties}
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
