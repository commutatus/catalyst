module Catalyst
  module Mcp
    module Tools
      module Models
        class ActionTool < Base
          class << self
            attr_accessor :cm_action, :exec_action, :form_input

            def build(cm_model, model, cm_action)
              Class.new(self).tap do |tool|
                tool.cm_model = cm_model
                tool.model = model
                tool.cm_action = cm_action
                tool.exec_action = cm_model.mcp_submit_action_for(cm_action) || cm_action
                tool.action_suffix cm_action.name
                tool.tool_name tool.name_for(model)
                tool.title cm_action.formatted_name
                tool.annotations DESTRUCTIVE_ANNOTATIONS
                tool.form_input = FormInput.for_action_fields(cm_model, cm_action.name)
                configure(tool)
                const_name = "#{Catalyst::Model.constant_name_for(model.name)}#{cm_action.name.camelize}"
                remove_const(const_name) if const_defined?(const_name, false)
                const_set(const_name, tool)
              end
            end

            def configure(_tool) = nil

            def permission_action = exec_action.name

            private

            def authorize_action!
              return if Catalyst::Authorization.allowed?(model.name, model, exec_action.name)

              raise ::Pundit::NotAuthorizedError
            end

            def action_scope
              Catalyst::Authorization.policy_scope(model.name, exec_action.name, nil, missing: :none)
            end

            def action_visible?(record)
              cm_action.display_if.call(record) ? true : false
            rescue
              false
            end

            def action_params(args, extra = {})
              form_args = form_input.params_for(args.except(*reserved_arg_names))
              values = extra
              values[model.model_name.param_key] = form_args if form_args.any? || form_input.any_input?
              ActionController::Parameters.new(values)
            end

            def reserved_arg_names = %w[id record_ids filters]

            def set_audit_context!
              ::Catalyst::Current.action_type = "#{exec_action.action_type}#{Mcp::AUDIT_MARKER}"
              ::Catalyst::Current.action_name = exec_action.name
            end

            def alert_body(alert)
              alert&.dig(:body)
            end

            def result_payload(result)
              case result
              when ActiveRecord::Base
                RecordSerializer.show(result, cm_model)
              when ActiveRecord::Relation, Array
                result.map { |item| item.is_a?(ActiveRecord::Base) ? RecordSerializer.fields(item, cm_model, :show) : item }
              when Hash
                result
              end
            rescue => e
              Rails.logger.error "[mcp] result serialization failed for #{tool_name}: #{e.class}: #{e.message}"
              nil
            end

            def row_identifier(record)
              column = cm_model.available_fields[:index].first
              column ? record.send(column.field_name) : record.id
            rescue
              record.id
            end
          end
        end
      end
    end
  end
end
