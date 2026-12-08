module Catalyst
  module Mcp
    module Tools
      module Models
        class ActionTool < Base
          class << self
            attr_accessor :ct_action, :exec_action, :form_input

            def build(ct_model, model, ct_action)
              Class.new(self).tap do |tool|
                tool.ct_model = ct_model
                tool.model = model
                tool.ct_action = ct_action
                tool.exec_action = ct_model.mcp_submit_action_for(ct_action) || ct_action
                tool.action_suffix ct_action.name
                tool.tool_name tool.name_for(model)
                tool.title ct_action.formatted_name
                tool.annotations DESTRUCTIVE_ANNOTATIONS
                tool.form_input = FormInput.for_action_fields(ct_model, ct_action.name)
                configure(tool)
                const_name = "#{Catalyst::Model.constant_name_for(model.name)}#{ct_action.name.camelize}"
                remove_const(const_name) if const_defined?(const_name, false)
                const_set(const_name, tool)
              end
            end

            def configure(_tool) = nil

            def permission_action = exec_action.name
          end
        end
      end
    end
  end
end
