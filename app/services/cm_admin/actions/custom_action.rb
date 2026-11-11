module CmAdmin
  module Actions
    class CustomAction < Base
      def call
        assign_instance_variable(:@current_action, action)
        set_audit_context(action_type: action.action_type.to_s, action_name: action.name)
        assign_instance_variable(:@ar_object, load_records)
        render_page { custom_action_formats }
      end

      private

      def load_records
        records = fetch_records_for_show_or_associated_action
        return setup_filtered_records(params, records) if action.parent == "index" && action.route_type.to_s != "member"

        load_and_authorize_resource
        ar_object
      end

      def custom_action_formats
        return {} unless %i[custom tab].include?(action.action_type)

        if action.child_records
          {html: (turbo_frame_request? || request.xhr?) ? {partial: "/cm_admin/main/associated_table"} : {render: action.layout}}
        elsif action.display_type == :page
          {html: {render: action.partial, layout: action.layout || "cm_admin"}}
        elsif action.display_type == :form_page
          action.parent_path = (action.parent == "index") ? ct_path(:index, action.model_name, nil) : ct_path(action.parent, action.model_name, ar_object.id)
          {html: {render: "/cm_admin/main/new"}}
        else
          code_block_formats
        end
      end

      def code_block_formats
        response_object = action.code_block.call(controller.instance_variable_get(:@response_object))
        return {json: {json: response_object}} if response_object.is_a?(Hash) || response_object.is_a?(Array)
        return code_block_success_formats(response_object) if response_object.errors.empty?

        parent_action = ::CmAdmin::Models::CustomAction.find_by(model, name: action.parent)
        if parent_action&.display_type == :form_page
          code_block_form_page_failure_formats(response_object)
        else
          code_block_failure_formats(response_object)
        end
      rescue => e
        code_block_error_formats(e)
      end

      def code_block_success_formats(response_object)
        redirection_url = if action.redirect_to.present?
          custom_action_redirection_url(response_object)
        elsif action.parent.present?
          CmAdmin::Models::CustomAction.find_by(model, name: action.parent).parent_path
        end
        show_path = (ct_path(:show, model, response_object.id) if cm_admin.respond_to?(:"cm_show_#{model.name.underscore}_path"))
        redirect_url = current_action.redirection_url.presence ||
          action.redirection_url.presence ||
          redirection_url.presence ||
          request.referrer ||
          show_path
        success_alert = action.success_message.call(ar_object).presence
        flash_alerts = [{
          type: :success,
          header: success_alert&.dig(:header),
          message: success_alert&.dig(:body),
          icon: success_alert&.dig(:icon) || "fa fa-check-circle"
        }]
        {
          html: {flash_alerts:, redirect_to: "#{redirect_url}#{row_anchor}", allow_other_host: true},
          json: {flash_alerts:, json: {status: "success", redirect_url: "#{redirect_url}#{row_anchor}"}}
        }
      end

      def code_block_form_page_failure_formats(response_object)
        message = response_object.errors.full_messages.join(", ")
        ar_object.errors.add(:base, message)
        {
          html: {render: "/cm_admin/main/new"},
          json: {json: {status: "error", message:}, status: :unprocessable_entity}
        }
      end

      def code_block_failure_formats(response_object)
        error_messages = response_object.errors.full_messages.map { |error_message| "<li>#{ERB::Util.html_escape(error_message)}</li>" }.join
        error_alert = action.error_message.call(ar_object, response_object.errors).presence
        message = error_alert&.dig(:body) || "<ul>#{error_messages}</ul>"
        flash_alerts = [{
          type: :error,
          header: error_alert&.dig(:header),
          message:,
          icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
        }]
        {
          turbo_stream: modal_body_stream(header: error_alert&.dig(:header), message:, icon: flash_alerts.first[:icon],
            form_object: response_object),
          html: {flash_alerts:, redirect_to: "#{request.referrer}#{row_anchor}"},
          json: {
            flash_alerts:,
            json: {status: "error", error_header: error_alert&.dig(:header), message:, error_icon: error_alert&.dig(:icon)},
            status: :unprocessable_entity
          }
        }.compact
      end

      def code_block_error_formats(err)
        error_alert = action.error_message.call(ar_object, err).presence
        error_msg = error_alert&.dig(:body) || err.message
        # error_message bodies are HTML from the DSL; exception messages are text and can echo user input.
        error_html = error_alert&.dig(:body) || ERB::Util.html_escape(err.message)
        flash_alerts = [{
          type: :error,
          header: error_alert&.dig(:header),
          message: "<ul><li>#{error_html}</li></ul>",
          icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
        }]
        {
          turbo_stream: modal_body_stream(header: error_alert&.dig(:header), message: flash_alerts.first[:message],
            icon: flash_alerts.first[:icon], form_object: (err.record if err.is_a?(ActiveRecord::RecordInvalid))),
          html: {flash_alerts:, redirect_to: "#{request.referrer}#{row_anchor}"},
          json: {json: {status: "error", message: error_msg}, status: :unprocessable_entity}
        }.compact
      end

      # For a modal custom action submitted with Turbo Stream accepted (custom_form_submit_controller.js), a failure
      # re-renders the open modal's body: the error alert at the top, and the form with the submitted values and
      # field errors. Successes and other requests keep the html/json formats.
      def modal_body_stream(header:, message:, icon:, form_object: nil)
        return unless action.display_type.in?(%i[modal form_modal]) && action.partial.blank?

        {
          stream: {
            action: :replace_all,
            target: "dialog[open] [id='#{action.modal_body_dom_id(params[:id])}']",
            partial: "cm_admin/main/custom_action_modal_body",
            locals: {
              custom_action: action,
              ar_object: (action.route_type.to_s == "member") ? ar_object : nil,
              form_object: (form_object if modal_form_object?(form_object)),
              error_alert: {header: header.presence || "#{action.formatted_name} was unsuccessful", message:, icon:}
            }
          },
          status: :unprocessable_entity
        }
      end

      # The failed record is re-rendered in the form only when it is the form's own record, so the form keeps the
      # submitted values and field errors. Any other object falls back to the form's usual record.
      def modal_form_object?(form_object)
        return false unless form_object.is_a?(model.ar_model)

        action.route_type.to_s != "member" || form_object.id == ar_object.id
      end

      def custom_action_redirection_url(response_object)
        redirect_to = action.redirect_to.call(ar_object)
        CmAdmin::Engine.mount_path +
          "/#{model.ar_model.model_name.route_key}/" +
          redirect_to&.gsub(":id", response_object&.id.to_s)
            &.gsub(":parent_id", ar_object&.id.to_s)
      end

      def row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ""
    end
  end
end
