module CmAdmin
  module Mcp
    module Tools
      module Models
        module GetTool
          module_function

          def build(cm_model, model)
            input_schema = build_input_schema
            output_schema = build_output_schema(cm_model)

            ToolFactory.define_tool(
              name: ToolFactory.tool_name(model, 'get'),
              description: tool_description(cm_model),
              input_schema:,
              output_schema:,
              annotations: { 
                read_only_hint: true,
                idempotent_hint: true,
                destructive_hint: false,
                open_world_hint: false
              }
            ) do |args, _ctx|
              policy_scope = Authorization.policy_scope(model)
              record = if model.respond_to?(:friendly)
                         policy_scope.friendly.find(args['id'])
                       else
                         policy_scope.find(args['id'])
                       end
              Authorization.authorize!(model, record, :show)
              Serializers::Show.serialize(cm_model, record)
            end
          end

          def build_input_schema
            {
              type: 'object',
              properties: {
                id: { type: 'string', description: 'Record ID or friendly ID (e.g., "123" or "CMAD-123")' }
              },
              required: ['id']
            }
          end

          def build_output_schema(cm_model)
            properties = ToolFactory.show_properties(cm_model)
            properties['nested_fields'] = { type: 'object', description: 'Nested field data' }
            { type: 'object', properties: properties }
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
