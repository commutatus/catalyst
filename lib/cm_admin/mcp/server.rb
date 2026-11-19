module CmAdmin
  module Mcp
    class Server < ::MCP::Server
      GLOBAL_TOOLS = [
        Tools::Global::ListModelsTool,
        Tools::Global::FetchOptionsTool,
        Tools::Global::CurrentUserTool,
        Tools::Global::FileUploadRequestTool
      ].freeze

      LIST_TOOLS_MUTEX = Mutex.new
      private_constant :LIST_TOOLS_MUTEX

      class << self
        def build
          project = Rails.application.config.x.project_settings
          env_prefix = Rails.env.production? ? "" : "#{Rails.env.downcase}_"
          new(
            name: "#{env_prefix}#{project.slug}",
            title: "#{env_prefix}#{project.name}",
            version: ::CmAdmin::VERSION,
            instructions: server_instructions(project),
            tools:,
            description: server_description,
            configuration: ::MCP::Configuration.new(around_request: Instrumentation.method(:around_request))
          )
        end

        def server_instructions(project)
          custom_prompt = ::CmAdmin.config.mcp_system_prompt
          return custom_prompt if custom_prompt.present?

          "Use these tools to read #{project.name} records (list, get and aggregate only)."
        end

        def tools
          @tools ||= build_tools!
        end

        def build_tools!
          @tools = Registry.mcp_models.flat_map { |model| Tools::Base.build_for(model) } +
            GLOBAL_TOOLS.each { |tool| tool.configure(tool) }
        end

        private

        def server_description
          project = Rails.application.config.x.project_settings
          <<~TEXT
            This MCP server provides access to the #{project.name} Platform.
            General guidance:
            - Most tools are grouped into 3 categories - List, Get and Aggregate (plus Create and Update on models that opt in)
            - Tools named after a model's custom or bulk actions run the same actions available in the admin UI; bulk action tools accept record_ids or a filters object.
            - Use List Tools with caution, request for only the fields that you need.
            - Use aggregate tools when the user asks for counts, sums, averages, or trends instead of retrieving all records.
            - Create and Update tools, when enabled, accept the fields of the model's form. For fields with x-helper-method, call fetch_options to get valid values.
            - Use current_user to identify the authenticated user behind the token.
          TEXT
        end
      end

      private

      def list_tools(...)
        ::CmAdmin::Authorization.load_permissions
        LIST_TOOLS_MUTEX.synchronize { with_visible_tools { super } }
      end

      def with_visible_tools
        all_tools = @tools
        @tools = all_tools.select do |_name, tool|
          !tool.respond_to?(:visible_to?) || tool.visible_to?(::Current.user)
        end
        yield
      ensure
        @tools = all_tools
      end
    end
  end
end
