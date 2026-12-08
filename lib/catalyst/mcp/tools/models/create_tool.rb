module Catalyst
  module Mcp
    module Tools
      module Models
        class CreateTool < Base
          action_suffix "create"

          class << self
            attr_accessor :form_input

            def available_for?(ct_model)
              ::Catalyst::Models::Action.find_by(ct_model, name: "create").present? &&
                FormInput.for_new_action(ct_model).any_input?
            end

            def configure(tool)
              tool.form_input = FormInput.for_new_action(tool.ct_model)
              tool.description tool_description(tool.ct_model)
              tool.input_schema tool.form_input.schema
              tool.annotations WRITE_ONLY_ANNOTATIONS
            end

            def perform(args, _server_context)
              ::Catalyst::Capabilities::ModelOperations.new(ct_model, operation: "create", source: "mcp").call(args)
            end

            private

            def tool_description(ct_model)
              "Create a #{ct_model.name} using the fields of its Catalyst form. " \
                "For fields with x-helper-method, call fetch_options first to get valid values. " \
                "Values outside a select field's options are rejected. " \
                "#{ct_model.name} is defined as #{ct_model.description}"
            end
          end
        end
      end
    end
  end
end
