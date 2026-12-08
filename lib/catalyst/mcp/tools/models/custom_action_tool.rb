module Catalyst
  module Mcp
    module Tools
      module Models
        class CustomActionTool < ActionTool
          class << self
            def configure(tool)
              tool.description tool_description(tool.ct_model, tool.ct_action)
              tool.input_schema input_schema_hash(tool.form_input, tool.ct_model, tool.ct_action)
            end

            def perform(args, _server_context)
              ::Catalyst::Capabilities::CustomAction.new(ct_model, ct_action, source: "mcp").call(args)
            end

            private

            def member_action?(action)
              action.route_type.to_s == "member" || action.path.to_s.include?(":id")
            end

            def input_schema_hash(form_input, ct_model, ct_action)
              schema = form_input.schema
              if member_action?(ct_action)
                schema[:properties] = {
                  id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CT-123")'}
                }.merge(schema[:properties])
                schema[:required] = ["id"] + Array(schema[:required])
              else
                filters = ToolSchema.filters_property(ct_model)
                schema[:properties][:filters] = filters if filters
              end
              schema
            end

            def tool_description(ct_model, ct_action)
              target = member_action?(ct_action) ? "a #{ct_model.name} record" : "#{ct_model.name} records"
              parts = ["Run the '#{ct_action.formatted_name}' action on #{target}."]
              detail = ct_action.modal_configuration&.dig(:description).presence || ct_action.page_description.presence
              parts << detail if detail
              parts << "#{ct_model.name} is defined as #{ct_model.description}"
              parts.join(" ")
            end
          end
        end
      end
    end
  end
end
