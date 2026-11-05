module CmAdmin
  module Mcp
    module Tools
      module Global
        class ListModelsTool < Base
          tool_name "list_models"
          description "List all MCP-enabled CmAdmin models and their available actions."
          input_schema({"type" => "object", "properties" => {}})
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
