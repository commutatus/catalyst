module CmAdmin
  module Mcp
    module Server
      module_function

      GLOBAL_TOOLS = [Tools::ListModelsTool, Tools::FetchOptionsTool].freeze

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
        tool_builders = [
          ModelResolver.mcp_models.flat_map { |model| ToolFactory.build(model) },
          GLOBAL_TOOLS.map(&:build)
        ]
        tool_builders.flatten
      end
    end
  end
end
