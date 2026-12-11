module Catalyst
  module Mcp
    class Server < ::MCP::Server
      GLOBAL_TOOLS = [
        Tools::Global::ListModelsTool,
        Tools::Global::FetchOptionsTool,
        Tools::Global::CurrentUserTool,
        Tools::Global::FileUploadRequestTool
      ].freeze

      class << self
        def build(user: ::Current.user)
          project = Rails.application.config.x.project_settings
          env_prefix = Rails.env.production? ? "" : "#{Rails.env.downcase}_"
          tools = tools_for(user)
          new(
            name: "#{env_prefix}#{project.slug}",
            title: "#{env_prefix}#{project.name}",
            version: ::Catalyst::VERSION,
            instructions: server_instructions(project),
            tools:,
            prompts: prompts_for(tools),
            description: server_description,
            configuration: ::MCP::Configuration.new(around_request: Instrumentation.method(:around_request))
          )
        end

        def server_instructions(project)
          custom_prompt = ::Catalyst.config.mcp_system_prompt
          return custom_prompt if custom_prompt.present?

          "Use these tools to work with #{project.name} records."
        end

        def tools
          @tools ||= build_tools!
        end

        # Only the tools the user may run, so tools/list and tools/call never see the rest.
        def tools_for(user)
          ::Catalyst::Authorization.load_permissions(user)
          granted = Array(::Catalyst::Current.user_permissions).pluck(:ar_model_name, :action_name).to_set
          tools.select { |tool| tool.visible_to?(granted) }
        end

        def prompts_for(tools)
          all_prompts.select { |prompt| !prompt.respond_to?(:visible_for?) || prompt.visible_for?(tools) }
        end

        def all_prompts
          (Catalyst.config.mcp_prompts + host_app_prompts).uniq
        end

        def build_tools!
          tools = Registry.mcp_models.flat_map { |model| Tools::Base.build_for(model) } +
            GLOBAL_TOOLS.each { |tool| tool.configure(tool) }
          ensure_unique_tool_names!(tools)
          @tools = tools
        end

        private

        # Resolving the constant from the path triggers the host's Zeitwerk autoload and stays reload-safe.
        def host_app_prompts
          root = Rails.root.join("app/mcp/prompts")
          return [] unless root.directory?

          Dir.glob(root.join("**/*.rb")).filter_map do |file|
            constant = "Mcp::Prompts::#{file.delete_prefix(root.to_s).delete_suffix(".rb").delete_prefix("/").camelize}"
            constant.constantize
          rescue NameError
            nil
          end.select { |prompt| prompt.is_a?(Class) && prompt < ::MCP::Prompt }
        end

        def ensure_unique_tool_names!(tools)
          duplicates = tools.group_by(&:tool_name).select { |_name, group| group.size > 1 }
          return if duplicates.empty?

          details = duplicates.map { |name, group| "#{name} (#{group.map { |tool| tool.try(:ct_model)&.name || tool.name }.join(", ")})" }
          raise Catalyst::Error, "MCP tool names must be unique: #{details.join("; ")}. Shorten or rename the models."
        end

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
    end
  end
end
