module Catalyst
  module Mcp
    module Tools
      module Models
        class UpdateTool < Base
          action_suffix "update"

          class << self
            attr_accessor :form_input

            def available_for?(cm_model)
              ::Catalyst::Models::Action.find_by(cm_model, name: "update").present? &&
                FormInput.for_edit_action(cm_model).any_input?
            end

            def configure(tool)
              tool.form_input = FormInput.for_edit_action(tool.cm_model)
              tool.description tool_description(tool.cm_model)
              tool.input_schema input_schema_hash(tool.form_input)
              tool.annotations WRITE_ONLY_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::Catalyst::Current.action_type = "default#{Mcp::AUDIT_MARKER}"
              ::Catalyst::Current.action_name = "update"

              policy_scope = Catalyst::Authorization.policy_scope(model.name, :update, missing: :none)
              record = Catalyst::Authorization.find_record(policy_scope, args["id"])
              record.assign_attributes(form_input.attributes_for(args.except("id"), record: model.find(record.id)))
              Catalyst::Authorization.authorize!(model.name, record, :update, missing: :deny)
              raise ActiveRecord::RecordInvalid, record unless Catalyst::Authorization.save_within_scope(record, policy_scope)

              RecordSerializer.show(record, cm_model)
            end

            private

            def input_schema_hash(form_input)
              schema = form_input.schema
              schema[:properties] = {
                id: {type: "string", description: 'Record ID or friendly ID (e.g., "123" or "CMAD-123")'}
              }.merge(schema[:properties])
              schema[:required] = ["id"]
              schema
            end

            def tool_description(cm_model)
              "Update a #{cm_model.name} by ID using the fields of its Catalyst edit form. " \
                "Send only the fields that need to change. " \
                "For fields with x-helper-method, call fetch_options first to get valid values. " \
                "Values outside a select field's options are rejected. " \
                "#{cm_model.name} is defined as #{cm_model.description}"
            end
          end
        end
      end
    end
  end
end
