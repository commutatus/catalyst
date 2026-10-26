module CmAdmin
  module Mcp
    module Server
      module_function

      GLOBAL_TOOLS = [Tools::Global::ListModelsTool, Tools::Global::FetchOptionsTool].freeze

      def build
        project = Rails.application.config.x.project_settings
        env_prefix = Rails.env.production? ? '' : "#{Rails.env.downcase}_"
        ::MCP::Server.new(
          name: "#{env_prefix}#{project.slug}",
          title: "#{env_prefix}#{project.name}",
          version: ::CmAdmin::VERSION,
          instructions: "Use these tools to read, create, and edit #{project.name} records (list, show, create, and edit).",
          tools: build_tools,
          description: server_description,
          configuration: ::MCP::Configuration.new(around_request: Instrumentation.method(:around_request))
        )
      end

      def server_instructions(project)
        custom_prompt = ::CmAdmin.config.mcp_system_prompt
        return custom_prompt if custom_prompt.present?

        "Use these tools to read #{project.name} records (list and show only)."
      end

      def build_tools
        tool_builders = [
          ModelResolver.mcp_models.flat_map { |model| ToolFactory.build(model) },
          GLOBAL_TOOLS.map(&:build)
        ]
        tool_builders.flatten
      end

      def server_description
        project = Rails.application.config.x.project_settings
        <<~TEXT
          This MCP server provides access to the #{project.name} Platform.
          General guidance:
          - Most tools are grouped into 3 categories - List, Get and Aggregate
          - Use List Tools with caution, request for only the fields that you need.
          - Use aggregate tools when the user asks for counts, sums, averages, or trends instead of retrieving all records.
        TEXT
      end
    end
  end
end
