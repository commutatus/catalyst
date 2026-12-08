module Catalyst
  module Mcp
    module Tools
      module Models
        class BulkActionTool < ActionTool
          class << self
            def configure(tool)
              tool.description tool_description(tool.ct_model, tool.ct_action)
              tool.input_schema input_schema_hash(tool.form_input, tool.ct_model, tool.ct_action)
            end

            def perform(args, _server_context)
              ::Catalyst::Capabilities::BulkAction.new(ct_model, ct_action, source: "mcp").call(args)
            end

            private

            def input_schema_hash(form_input, ct_model, ct_action)
              form_schema = form_input.schema
              form_properties = form_schema[:properties] || {}
              properties = {
                record_ids: {
                  type: "array",
                  items: {type: %w[string integer]},
                  description: "IDs of the records to run '#{ct_action.formatted_name}' on. " \
                    "Omit when using filters to select records instead; when both are given, filters narrow record_ids"
                }
              }.merge(form_properties)
              filters = ToolSchema.filters_property(ct_model)
              properties[:filters] = filters if filters
              {type: "object", properties:, required: Array(form_schema[:required])}
            end

            def tool_description(ct_model, ct_action)
              parts = ["Run the '#{ct_action.formatted_name}' bulk action on #{ct_model.name} records."]
              detail = ct_action.modal_configuration&.dig(:description).presence || ct_action.page_description.presence
              parts << detail if detail
              parts << "#{ct_model.name.pluralize} are defined as #{ct_model.description}"
              parts.join(" ")
            end
          end
        end
      end
    end
  end
end
