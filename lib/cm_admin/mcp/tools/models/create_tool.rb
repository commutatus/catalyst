module CmAdmin
  module Mcp
    module Tools
      module Models
        class CreateTool < Base
          action_suffix "create"

          class << self
            attr_accessor :form_input

            def available_for?(cm_model)
              ::CmAdmin::Models::Action.find_by(cm_model, name: "create").present? &&
                FormInput.for_new_action(cm_model).any_input?
            end

            def configure(tool)
              tool.form_input = FormInput.for_new_action(tool.cm_model)
              tool.description tool_description(tool.cm_model)
              tool.input_schema tool.form_input.schema
              tool.annotations WRITE_ONLY_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::CmCurrent.action_type = "default"
              ::CmCurrent.action_name = "create"

              record = model.new(form_input.attributes_for(args))
              CmAdmin::Authorization.authorize!(model.name, record, :create, missing: :deny)
              scope = CmAdmin::Authorization.policy_scope(model.name, :create, missing: :none)
              raise ActiveRecord::RecordInvalid, record unless CmAdmin::Authorization.save_within_scope(record, scope)

              RecordSerializer.show(record, cm_model)
            end

            private

            def tool_description(cm_model)
              "Create a #{cm_model.name} using the fields of its cm-admin form. " \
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
