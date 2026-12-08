module Catalyst
  module Capabilities
    class Action < Base
      attr_reader :ct_action, :exec_action, :form_input

      def initialize(ct_model, ct_action, source: "workflow")
        super(ct_model, source:)
        @ct_action = ct_action
        @exec_action = ct_model.mcp_submit_action_for(ct_action) || ct_action
        @form_input = Mcp::FormInput.for_action_fields(ct_model, ct_action.name)
      end

      private

      def authorize_action!
        return if Catalyst::Authorization.allowed?(model.name, model, exec_action.name)

        raise ::Pundit::NotAuthorizedError
      end

      def action_scope
        Catalyst::Authorization.policy_scope(model.name, exec_action.name, nil, missing: :none)
      end

      def action_visible?(record)
        ct_action.display_if.call(record) ? true : false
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
        ::Catalyst::Current.action_type = "#{exec_action.action_type}-via-#{source}"
        ::Catalyst::Current.action_name = exec_action.name
      end

      def alert_body(alert)
        alert&.dig(:body)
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
        Rails.logger.error "[#{source}] result serialization failed for #{ct_model.name}##{ct_action.name}: #{e.class}: #{e.message}"
        nil
      end
    end
  end
end
