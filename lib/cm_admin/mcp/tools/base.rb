module CmAdmin
  module Mcp
    module Tools
      READ_ONLY_ANNOTATIONS = {
        read_only_hint: true,
        idempotent_hint: true,
        destructive_hint: false,
        open_world_hint: false
      }.freeze

      WRITE_ONLY_ANNOTATIONS = {
        read_only_hint: false,
        idempotent_hint: false,
        destructive_hint: false,
        open_world_hint: false
      }.freeze

      class Base < ::MCP::Tool
        MAX_TOOL_NAME_LENGTH = 64

        class << self
          attr_accessor :cm_model, :model

          # Call this method to set the action suffix for the tool
          def action_suffix(value = nil)
            @action_suffix = value if value
            @action_suffix
          end

          def build_for(cm_model)
            model = cm_model.name.constantize
            model_tools.filter_map do |tool_class|
              next unless cm_model.available_mcp_actions.include?(tool_class.action_suffix.to_sym)

              tool_class.build(cm_model, model) if tool_class.available_for?(cm_model)
            end
          rescue => e
            Rails.logger.error "[mcp] failed to build tools for #{cm_model.name}: #{e.class}: #{e.message}"
            []
          end

          def build(cm_model, model)
            Class.new(self).tap do |tool|
              tool.cm_model = cm_model
              tool.model = model
              tool.tool_name name_for(model)
              tool.annotations READ_ONLY_ANNOTATIONS
              configure(tool)
              const_name = model.name.gsub("::", "")
              remove_const(const_name) if const_defined?(const_name, false)
              const_set(const_name, tool)
            end
          end

          def available_for?(_cm_model) = true

          def configure(_tool) = nil

          def name_for(model)
            base = model.name.underscore
            name = "#{base}_#{action_suffix}"
            return name if name.length <= MAX_TOOL_NAME_LENGTH

            keep = MAX_TOOL_NAME_LENGTH - action_suffix.length - 1
            "#{base[0, keep]}_#{action_suffix}"
          end

          def call(server_context: nil, **args)
            CmAdmin::Authorization.load_permissions
            data = perform(args.transform_keys(&:to_s), server_context)
            ::MCP::Tool::Response.new(
              [{type: "text", text: data.to_json}],
              structured_content: data
            )
          rescue ActiveRecord::RecordNotFound
            error_response("Record not found")
          rescue ::Pundit::NotAuthorizedError
            error_response("Forbidden")
          rescue ArgumentError => e
            error_response("ArgumentError", e.message)
          rescue ActiveRecord::RecordInvalid => e
            error_response("Validation failed", e.message)
          rescue => e
            Rails.logger.error "[mcp] tool #{tool_name} error: #{e.class}: #{e.message}"
            error_response("InternalError", "Something went wrong")
          end

          def perform(_args, _server_context)
            raise NotImplementedError
          end

          private

          def model_tools
            [Models::ListTool, Models::GetTool, Models::AggregateTool, Models::CreateTool, Models::UpdateTool]
          end

          def error_response(error, message = error)
            payload = {error:, message:}
            ::MCP::Tool::Response.new([{type: "text", text: payload.to_json}], error: true)
          end
        end
      end
    end
  end
end
