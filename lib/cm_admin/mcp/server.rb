module CmAdmin
  module Mcp
    # Builds the MCP::Server with per-model list/show tools and the global
    # list_models tool.
    module Server
      module_function

      def build
        project = Rails.application.config.x.project_settings
        ::MCP::Server.new(
          name: project.slug,
          title: project.name,
          version: ::CmAdmin::VERSION,
          instructions: "Use these tools to read #{project.name} records (list and show only).",
          tools: build_tools
        )
      end

      def build_tools
        tools = []
        ModelResolver.mcp_models.each do |model|
          tools.concat(ToolFactory.build(model))
        rescue StandardError => e
          Rails.logger.error "[mcp] failed to build tools for #{model.name}: #{e.class}: #{e.message}"
        end
        tools << Tools::ListModelsTool.build
        tools
      end
    end
  end
end
