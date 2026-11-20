module CmAdmin
  module Mcp
    module Tools
      module Models
        # Runs a CustomAction through the action's own code block — the same
        # execution path as the UI submit. Member actions run on a single record
        # selected by `id`; collection actions run on the permission-scoped
        # records, optionally narrowed by a `filters` object.
        class CustomActionTool < ActionTool
          class << self
            def configure(tool)
              tool.description tool_description(tool.cm_model, tool.cm_action)
              tool.input_schema input_schema_hash(tool.form_input, tool.cm_model, tool.cm_action)
            end

            def perform(args, _server_context)
              set_audit_context!
              authorize_action!
              member_action?(cm_action) ? perform_on_record(args) : perform_on_collection(args)
            end

            private

            def member_action?(action)
              action.route_type.to_s == "member" || action.path.to_s.include?(":id")
            end

            def perform_on_record(args)
              record = CmAdmin::Authorization.find_record(action_scope, args["id"])
              raise ::Pundit::NotAuthorizedError unless action_visible?(record)

              cm_model.current_action = cm_action
              cm_model.params = action_params(args, id: record.id)
              response_for(exec_action.code_block.call(nil), record)
            end

            def perform_on_collection(args)
              records = collection_records(args)
              raise ::Pundit::NotAuthorizedError unless records.exists? && action_visible?(nil)

              cm_model.current_action = cm_action
              cm_model.params = action_params(args, filters: args["filters"].presence || {})
              response_for(exec_action.code_block.call(records), records)
            end

            def collection_records(args)
              (Array(cm_model.default_scopes) + Array(cm_action.scopes)).compact.uniq
                .reduce(action_scope) { |records, scope| records.send(scope) }
                .then { |records| Filters.apply(records, cm_model, args["filters"], strict: true) }
            end

            def response_for(result, record)
              if result.respond_to?(:errors) && result.errors.any?
                alert = cm_action.error_message.call(record, result.errors).presence
                return {success: false, message: alert_body(alert) || result.errors.full_messages.join(", ")}
              end

              alert = cm_action.success_message.call(record).presence
              {success: true, message: alert_body(alert) || "#{cm_action.formatted_name} was successful",
               record: result_payload(result)}.compact
            end

            def input_schema_hash(form_input, cm_model, cm_action)
              schema = form_input.schema
              if member_action?(cm_action)
                schema[:properties] = {
                  id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CMAD-123")'}
                }.merge(schema[:properties])
                schema[:required] = ["id"] + Array(schema[:required])
              else
                filters = ToolSchema.filters_property(cm_model)
                schema[:properties][:filters] = filters if filters
              end
              schema
            end

            def tool_description(cm_model, cm_action)
              target = member_action?(cm_action) ? "a #{cm_model.name} record" : "#{cm_model.name} records"
              parts = ["Run the '#{cm_action.formatted_name}' action on #{target}."]
              detail = cm_action.modal_configuration&.dig(:description).presence || cm_action.page_description.presence
              parts << detail if detail
              parts << "#{cm_model.name} is defined as #{cm_model.description}"
              parts.join(" ")
            end
          end
        end
      end
    end
  end
end
