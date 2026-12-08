module Catalyst
  module Capabilities
    class CustomAction < Action
      private

      def perform(args)
        set_audit_context!
        authorize_action!
        member_action?(ct_action) ? perform_on_record(args) : perform_on_collection(args)
      end

      def member_action?(action)
        action.route_type.to_s == "member" || action.path.to_s.include?(":id")
      end

      def perform_on_record(args)
        record = Catalyst::Authorization.find_record(action_scope, args["id"])
        raise ::Pundit::NotAuthorizedError unless action_visible?(record)

        ct_model.current_action = ct_action
        ct_model.params = action_params(args, id: record.id)
        response_for(exec_action.code_block.call(nil), record)
      end

      def perform_on_collection(args)
        records = collection_records(args)
        raise ::Pundit::NotAuthorizedError unless records.exists? && action_visible?(nil)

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
    end
  end
end
