module CmAdmin
  module Mcp
    module Tools
      module Global
        class ListModelsTool < Base
          tool_name "list_models"
          description "List all MCP-enabled CmAdmin models and their available actions."
          input_schema({"type" => "object", "properties" => {}})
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
              {
                models: Registry.mcp_models.map do |model|
                  {
                    name: model.name,
                    slug: model.name.underscore,
                    actions: model.available_mcp_actions,
                    description: model.description
                  }
                end
              }
            end
          end
        end
      end
    end
  end
end
