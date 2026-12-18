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
              set_audit_context!
              authorize_action!
              member_action?(ct_action) ? perform_on_record(args) : perform_on_collection(args)
            end

            private

            def member_action?(action)
              action.route_type.to_s == "member" || action.path.to_s.include?(":id")
            end

            def perform_on_record(args)
              record = Catalyst::Authorization.find_record(action_scope, args["id"])
              raise Catalyst::NotAuthorizedError unless action_visible?(record)

              ct_model.current_action = ct_action
              ct_model.params = action_params(args, id: record.id)
              response_for(exec_action.code_block.call(nil), record)
            end

            def perform_on_collection(args)
              records = collection_records(args)
              raise Catalyst::NotAuthorizedError unless records.exists? && action_visible?(nil)

              ct_model.current_action = ct_action
              ct_model.params = action_params(args, filters: args["filters"].presence || {})
              response_for(exec_action.code_block.call(records), records)
            end

            def collection_records(args)
              (Array(ct_model.default_scopes) + Array(ct_action.scopes)).compact.uniq
                .reduce(action_scope) { |records, scope| records.send(scope) }
                .then { |records| Filters.apply(records, ct_model, args["filters"], strict: true) }
            end

            def response_for(result, record)
              if result.respond_to?(:errors) && result.errors.any?
                alert = ct_action.error_message.call(record, result.errors).presence
                return {success: false, message: alert_body(alert) || result.errors.full_messages.join(", ")}
              end

              alert = ct_action.success_message.call(record).presence
              {success: true, message: alert_body(alert) || "#{ct_action.formatted_name} was successful",
               record: result_payload(result)}.compact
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
