module Catalyst
  module Actions
    class Bulk < Base
      Result = Struct.new(:successful_records, :failed_records, :redirect_url, :action_name, :execution_mode)

      def call
        Catalyst::Authorization.authorize!(model.name, ar_model, action.name)
        # The page offers a bulk action before any record is selected, so its display_if has no record to receive.
        Catalyst::Authorization.ensure_offered!(action, nil)
        authorize_selected_records!
        set_audit_context(action_type: action.action_type.to_s, action_name: action.name)
        result = process
        successful_records = result.successful_records
        failed_records = result.failed_records
        success_attributes = if successful_records.present? || (result.execution_mode == :bulk && failed_records.blank?)
          alert_attributes(records: successful_records, type: :success, action_name: result.action_name, execution_mode: result.execution_mode)
        end
        error_attributes = alert_attributes(records: failed_records, type: :error) if failed_records.present?
        redirect_url = result.redirect_url.to_s
        notify_bulk_action(failed_records)

        respond(
          html: {flash_alerts: [success_attributes, error_attributes].compact, redirect_to: redirect_url},
          turbo_stream: turbo_stream_response(success_attributes, error_attributes, redirect_url)
        )
      end

      def process
        processor = Catalyst::BulkActionProcessor.new(action, model, params)
        execution_mode = action.execution_mode.to_sym
        if execution_mode == :bulk
          processor.perform_bulk_action
        else
          processor.perform_individual_action
        end

        redirect_url = URI.parse(controller.request.referrer.presence || "/")
        query_params = URI.decode_www_form(redirect_url.query || "").to_h
        selected_ids = params[:selected_ids]&.split(",") || []
        valid_ids = validate_selected_ids(selected_ids, redirect_url)
        query_params["selected_ids"] = valid_ids.join(",") if valid_ids.present?
        query_params.delete("selected_ids") if valid_ids.blank?

        failed_ids = processor.invalid_records.map(&:failed_id).flatten.map(&:to_i)
        valid_failed_ids = (failed_ids & valid_ids.map(&:to_i)).join(",")
        query_params["selected_ids"] = valid_failed_ids if valid_failed_ids.present?
        redirect_url.query = URI.encode_www_form(query_params)

        Result.new(successful_records: processor.success_records,
          failed_records: processor.invalid_records,
          redirect_url:,
          action_name: action.display_name || action.name.humanize,
          execution_mode:)
      end

      private

      # The block receives the posted ids as they are, so ids outside the permission's scope are refused before it runs.
      # Models with override_policy and no scope class for the action have no scope to check against.
      def authorize_selected_records!
        return unless Catalyst::Authorization.scope_class(model.name, action.name)

        selected_ids = params[:selected_ids].to_s.split(",").uniq
        scope = reachable_records(action.name)
        return if scope.where(id: selected_ids).count == selected_ids.size

        raise ::Pundit::NotAuthorizedError, Catalyst::Authorization::OUT_OF_SCOPE_MESSAGE
      end

      def notify_bulk_action(failed_records)
        errors = failed_records.map { |record| {ids: Array(record.failed_id).map(&:to_i), message: record.error_message} }
        failed_ids = errors.flat_map { |error| error[:ids] }
        selected_ids = params[:selected_ids].to_s.split(",").map(&:to_i)
        notify_action(succeeded_ids: selected_ids - failed_ids, failed_ids:, errors:)
      end

      def turbo_stream_response(success_attributes, error_attributes, redirect_url)
        return modal_alerts_format([success_attributes, error_attributes].compact) if error_attributes

        {flash_alerts: [success_attributes].compact, redirect_to: redirect_url, status: :see_other}
      end

      def alert_attributes(records:, type:, action_name: nil, execution_mode: nil)
        if type == :success
          default_message = if execution_mode == :bulk
            "Your #{action_name} was processed successfully"
          else
            "#{records.size} rows were processed successfully"
          end
          message_alert = action.success_message.call(records).presence
          message = message_alert&.dig(:body) || default_message
          default_icon = "fa fa-check-circle"
        else
          failed_errors = records.map { |r| "<li>#{r.formatted_error_message}</li>" }.join
          failed_count = records.sum { |r| r.failed_id.is_a?(Array) ? r.failed_id.size : 1 }
          default_message = "<div>#{failed_count} #{"row".pluralize(failed_count)} #{(failed_count == 1) ? "was" : "were"} unsuccessful</div><ul>#{failed_errors}</ul>"
          message_alert = action.error_message.call(records).presence
          message = message_alert&.dig(:body).presence || default_message
          default_icon = "fa fa-circle-xmark"
        end
        {
          type:,
          header: message_alert&.dig(:header),
          message:,
          icon: message_alert&.dig(:icon) || default_icon
        }
      end
    end
  end
end
