module Catalyst
  module Mcp
    module Tools
      module Global
        class ListModelsTool < Base
          tool_name "list_models"
          description "List the MCP-enabled Catalyst models you have access to and the actions you can run on them."
          input_schema({type: "object", properties: {}})
          output_schema({
            "type" => "object",
            "properties" => {
              "models" => {
                "type" => "array",
                "items" => {
                  "type" => "object",
                  "properties" => {
                    "name" => {"type" => "string"},
                    "slug" => {"type" => "string"},
                    "actions" => {"type" => "array", "items" => {"type" => "string"}},
                    "description" => {"type" => %w[string null]}
                  },
                  "required" => %w[name slug actions description]
                }
              }
            },
            "required" => ["models"]
          })
          annotations read_only_hint: true, idempotent_hint: true

          class << self
            def perform(_args, _server_context)
              permitted = permitted_actions
              models = Registry.mcp_models.select { |model| permitted.key?(model.name) }
              {
                models: models.map do |model|
                  {
                    name: model.name,
                    slug: model.mcp_name,
                    actions: model.available_mcp_actions.select { |action| permitted[model.name].include?(action.to_s) },
                    description: model.description
                  }
                end
              }
            end

            private

            def permitted_actions
              Server.tools_for(::Current.user).select(&:ct_model).group_by { |tool| tool.ct_model.name }
                .transform_values { |tools| tools.map { |tool| tool.action_suffix.to_s } }
            end
          end
        end
      end
    end
  end
end
