module Catalyst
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

      DESTRUCTIVE_ANNOTATIONS = WRITE_ONLY_ANNOTATIONS.merge(destructive_hint: true).freeze

      class Base < ::MCP::Tool
        MAX_TOOL_NAME_LENGTH = 64

        class << self
          attr_accessor :ct_model, :model

          # Call this method to set the action suffix for the tool
          def action_suffix(value = nil)
            @action_suffix = value if value
            @action_suffix
          end

          def build_for(ct_model)
            model = ct_model.name.constantize
            tools = model_tools.filter_map do |tool_class|
              next unless ct_model.available_mcp_actions.include?(tool_class.action_suffix.to_sym)

              tool_class.build(ct_model, model) if tool_class.available_for?(ct_model)
            end
            tools + action_tools_for(ct_model, model, taken_names: tools.map(&:tool_name))
          rescue => e
            Rails.logger.error "[mcp] failed to build tools for #{ct_model.name}: #{e.class}: #{e.message}"
            []
          end

          def build(ct_model, model)
            Class.new(self).tap do |tool|
              tool.ct_model = ct_model
              tool.model = model
              tool.action_suffix action_suffix
              tool.tool_name name_for(model)
              tool.annotations READ_ONLY_ANNOTATIONS
              configure(tool)
              const_name = Catalyst::Model.constant_name_for(model.name)
              remove_const(const_name) if const_defined?(const_name, false)
              const_set(const_name, tool)
            end
          end

          def available_for?(_ct_model) = true

          def configure(_tool) = nil

          def name_for(model)
            base = Catalyst::Model.mcp_name_for(model.name)
            name = "#{base}_#{action_suffix}"
            return name if name.length <= MAX_TOOL_NAME_LENGTH

            keep = MAX_TOOL_NAME_LENGTH - action_suffix.length - 1
            "#{base[0, keep]}_#{action_suffix}"
          end

          def call(server_context: nil, **args)
            Catalyst::Authorization.load_permissions
            ::PaperTrail.request.whodunnit = ::Current.user&.id if defined?(::PaperTrail)

            data = perform(args.transform_keys(&:to_s), server_context)
            data = data.merge(resource_schema:) if data.is_a?(Hash) && ct_model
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

          def permission_action = action_suffix

          def visible_to?(granted)
            ct_model.nil? || granted.include?([ct_model.name, permission_action.to_s])
          end

          private

          def action_tools_for(ct_model, model, taken_names: [])
            ct_model.mcp_exposable_actions.filter_map do |action|
              next unless ct_model.available_mcp_actions.include?(action.name.to_sym)

              klass = (action.action_type.to_s == "bulk_action") ? Models::BulkActionTool : Models::CustomActionTool
              tool = klass.build(ct_model, model, action)
              if taken_names.include?(tool.tool_name)
                Rails.logger.warn "[mcp] skipping duplicate tool name #{tool.tool_name} for #{ct_model.name}##{action.name}"
                next
              end
              taken_names << tool.tool_name
              tool
            rescue => e
              Rails.logger.error "[mcp] failed to build action tool for #{ct_model.name}##{action.name}: #{e.class}: #{e.message}"
              nil
            end
          end

          def model_tools
            [Models::ListTool, Models::GetTool, Models::AggregateTool, Models::SearchTool, Models::CreateTool, Models::UpdateTool]
          end

          def error_response(error, message = error)
            payload = {error:, message:}
            ::MCP::Tool::Response.new([{type: "text", text: payload.to_json}], error: true)
          end

          # The same scopes the admin index applies, so MCP selections match what the UI lists.
          def apply_index_scopes(relation)
            scopes = Array(ct_model.default_scopes) + Array(ct_model.find_action(:index)&.scopes)
            scopes.compact.uniq.reduce(relation) { |records, scope| records.send(scope) }
          end

          # Attached to every model result so the assistant works from the real schema instead of guessing.
          # Memoized per tool class: columns, scopes and constraints only change with a deploy.
          def resource_schema
            @resource_schema ||= begin
              filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
              columns = ct_model.ar_model.columns.select { |column| filter.filter(column.name => column.name)[column.name] == column.name }
              {
                columns: columns.to_h { |column| [column.name, column.type] },
                scopes: Array(ct_model.policy_scopes).map { |scope| scope[:scope_name].to_s },
                required_for_create: columns.filter_map do |column|
                  column.name unless column.null || column.default || column.default_function || column.name.in?(%w[id created_at updated_at])
                end
              }
            end
          end
        end
      end
    end
  end
end
