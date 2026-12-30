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

            private

            def authorize_action!
              return if Catalyst::Authorization.allowed?(model.name, model, exec_action.name)

              raise Catalyst::NotAuthorizedError
            end

            def action_scope(listing: nil)
              Catalyst::Authorization.records_for(model.name, exec_action.name, listing:)
            end

            def action_visible?(record) = ct_action.offered_for?(record)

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
              body = alert&.dig(:body)
              body && CGI.unescapeHTML(body.to_s)
            end

            def result_payload(result)
              case result
              when ActiveRecord::Base
                RecordSerializer.show(result, ct_model)
              when ActiveRecord::Relation, Array
                result.map { |item| item.is_a?(ActiveRecord::Base) ? RecordSerializer.fields(item, ct_model, :show) : item }
              when Hash
                result
              end
            rescue => e
              Rails.logger.error "[mcp] result serialization failed for #{tool_name}: #{e.class}: #{e.message}"
              nil
            end

            def row_identifier(record)
              column = RecordSerializer.visible_fields(ct_model, :index).first
              value = RecordSerializer.fields(record, ct_model, :index, visible: [column]).values.first if column
              value.nil? ? record.id : value
            rescue
              record.id
            end
          end
        end
      end
    end
  end
end
