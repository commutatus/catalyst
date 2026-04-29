module CmAdmin
  module Mcp
    module Tools
      # Tool returning the list of MCP-enabled CmAdmin models with their
      # exposed actions. Useful for discovery by MCP clients.
      module ListModelsTool
        module_function

        def build
          ::MCP::Tool.define(
            name: 'list_models',
            description: 'List all MCP-enabled CmAdmin models and their available actions.',
            input_schema: { 'type' => 'object', 'properties' => {} },
            annotations: { read_only_hint: true, idempotent_hint: true }
          ) do |server_context: nil, **_args|
            _ = server_context
            models = ModelResolver.mcp_models.map do |model|
              {
                name: model.name,
                slug: model.name.underscore,
                actions: model.mcp_action_list
              }
            end
            ::MCP::Tool::Response.new(
              [{ type: 'text', text: models.to_json }],
              structured_content: { models: models }
            )
          end
        end
      end
    end
  end
end
