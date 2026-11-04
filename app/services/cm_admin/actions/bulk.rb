module CmAdmin
  module Actions
    class Bulk < Base
      Result = Struct.new(:successful_records, :failed_records, :redirect_url, :action_name, :execution_mode)

      def call
        set_audit_context(action_type: action.action_type.to_s, action_name: action.name)
        result = process
        successful_records = result.successful_records
        failed_records = result.failed_records
        success_attributes = if successful_records.present? || (result.execution_mode == :bulk && failed_records.blank?)
          alert_attributes(records: successful_records, type: :success, action_name: result.action_name, execution_mode: result.execution_mode)
        end
        error_attributes = alert_attributes(records: failed_records, type: :error) if failed_records.present?
        redirect_url = result.redirect_url.to_s

        respond(
          html: {flash_alerts: [success_attributes, error_attributes].compact, redirect_to: redirect_url},
          json: json_response(success_attributes, error_attributes, redirect_url)
        )
      end

      def process
        processor = CmAdmin::BulkActionProcessor.new(action, model, params)
        execution_mode = action.execution_mode.to_sym
        if execution_mode == :bulk
          processor.perform_bulk_action
        else
          processor.perform_individual_action
        end

        redirect_url = URI.parse(controller.request.referrer)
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

      def json_response(success_attributes, error_attributes, redirect_url)
        return {flash_alerts: [success_attributes].compact, json: {status: "success", redirect_url:}} unless error_attributes

        payload = {
          status: "error",
          error_header: error_attributes[:header].presence || "#{action.formatted_name} was unsuccessful",
          message: error_attributes[:message],
          error_icon: error_attributes[:icon]
        }
        if success_attributes
          payload.merge!(
            status: "partial_success",
            success_header: success_attributes[:header].presence || "#{action.formatted_name} was successful",
            success_message: success_attributes[:message],
            success_icon: success_attributes[:icon]
          )
        end
        {json: payload, status: :unprocessable_entity}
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
