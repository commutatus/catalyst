module Catalyst
  module Capabilities
    class BulkAction < Action
      private

      def perform(args)
        set_audit_context!
        authorize_action!
        raise ::Pundit::NotAuthorizedError unless action_visible?(nil)

        ids, failures = resolve_ids(args)
        processor = run_processor(ids, args) if ids.any?
        bulk_response(ids, failures, processor)
      end

      def bulk_mode? = exec_action.execution_mode.to_s == "bulk"

      def resolve_ids(args)
        record_ids = Array(args["record_ids"]).map { |id| id.to_s.strip }.compact_blank
        filters = args["filters"].presence
        raise ArgumentError, "Provide record_ids or filters to select records" if record_ids.empty? && filters.nil?

        scope = selection_scope
        failures = []
        ids = record_ids.filter_map do |id|
          Catalyst::Authorization.find_record(scope, id).id
        rescue ActiveRecord::RecordNotFound
          failures << failure_entry(id, nil, "Record not found or outside your permission scope")
          nil
        end.uniq
        return [ids, failures] unless filters

        scope = scope.where(id: ids) if record_ids.any?
        filtered = Filters.apply(scope, ct_model, filters, strict: true).pluck(:id).uniq
        failures += (ids - filtered).map { |id| failure_entry(id, nil, "Record does not match the given filters") }
        [filtered, failures]
      end

      def selection_scope
        index_action = ::Catalyst::Models::Action.find_by(ct_model, name: "index")
        scopes = (Array(ct_model.default_scopes) + Array(index_action&.scopes)).compact.uniq
        scopes.reduce(action_scope) { |records, scope| records.send(scope) }
      end

      def run_processor(ids, args)
        ct_model.current_action = ct_action
        params = ct_model.params = action_params(args, selected_ids: ids.join(","), ids:)
        processor = Catalyst::BulkActionProcessor.new(exec_action, ct_model, params)
        bulk_mode? ? processor.perform_bulk_action : processor.perform_individual_action
      end

      def processor_failures(processor)
        processor.invalid_records.flat_map do |record|
          identifier = record.row_identifier unless bulk_mode?
          Array(record.failed_id).map { |id| failure_entry(id, identifier, record.error_message.to_s) }
        end
      end

      def failure_entry(id, identifier, reason)
        {id:, record: identifier, reason:}
      end

      def bulk_response(ids, failures, processor)
        run_failures = processor ? processor_failures(processor) : []
        success_count = ids.size - run_failures.size
        failures += run_failures
        response = {success: ids.any? && failures.empty?, success_count:, failure_count: failures.size, failures:}
        response[:message] = success_message(processor.success_records, success_count) if success_count.positive?
        if failures.any?
          response[:error_message] = failure_message(failures, processor&.invalid_records.to_a)
        elsif ids.empty?
          response[:error_message] = "No records matched the selection"
        end
        response
      end

      def success_message(records, count)
        custom_alert(exec_action.success_message, records) ||
          (bulk_mode? ? "Your #{ct_action.formatted_name} was processed successfully" : "#{rows_phrase(count)} processed successfully")
      end

      def failure_message(failures, invalid_records)
        custom = custom_alert(exec_action.error_message, invalid_records) if invalid_records.any?
        custom || "#{rows_phrase(failures.size)} unsuccessful: " +
          failures.group_by { |f| f[:reason] }.map { |reason, group|
            "#{group.map { |f| f[:record] || f[:id] }.join(", ")} - #{reason}"
          }.join("; ")
      end

      def custom_alert(callback, records)
        alert_body(callback.call(records).presence).presence
      rescue => e
        Rails.logger.error "[#{source}] alert callback failed for #{ct_model.name}##{ct_action.name}: #{e.class}: #{e.message}"
        nil
      end

      def rows_phrase(count)
        "#{count} #{"row".pluralize(count)} #{(count == 1) ? "was" : "were"}"
      end
    end
  end
end
