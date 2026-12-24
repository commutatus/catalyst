module Catalyst
  module Actions
    class CustomAction < Base
      def call
        assign_instance_variable(:@current_action, action)
        set_audit_context(action_type: action.action_type.to_s, action_name: action.name)
        assign_instance_variable(:@ar_object, load_records)
        Catalyst::Authorization.ensure_offered!(action, ar_object) unless pending_redirect
        render_page { custom_action_formats }
      end

      private

      def load_records
        return load_commentable if creates_comment?

        if action.route_type.to_s == "collection"
          Catalyst::Authorization.authorize!(model.name, model.ar_model, action.name)
          filter_action = action.filters.present? ? action : Catalyst::Models::Action.find_by(model, name: "index") || action
          records = apply_scopes(fetch_records_for_show_or_associated_action, filter_action)
          filter_params = model.filter_params(params, action: filter_action)
          return Catalyst::Models::Filter.filtered_data(filter_params, records, filter_action.filters)
        end
        if action.parent == "index" && action.route_type.to_s != "member"
          Catalyst::Authorization.authorize!(model.name, model.ar_model, action.name)
          return setup_filtered_records(params, fetch_records_for_show_or_associated_action)
        end

        load_and_authorize_resource
        ar_object
      end

      # The action's block receives @response_object, so it comments on the record that was authorised here.
      def load_commentable
        commentable = Catalyst::Authorization.find_commentable!(*params.require(:ct_comment).values_at(:commentable_type, :commentable_id))
        assign_instance_variable(:@response_object, commentable)
      end

      def creates_comment? = model.name == "Catalyst::Comment" && action.name == "comments_create"

      def custom_action_formats
        return {} unless %i[custom tab].include?(action.action_type)

        if action.child_records
          {html: (turbo_frame_request? || request.xhr?) ? {partial: "/catalyst/main/associated_table"} : {render: action.layout}}
        elsif action.display_type == :page
          {html: {render: action.partial, layout: action.layout || "catalyst"}}
        elsif action.display_type == :form_page
          parent = action.parent || ((action.route_type.to_s == "collection") ? "index" : "show")
          action.parent_path = (parent == "index") ? ct_path(:index, action.model_name, nil) : ct_path(parent, action.model_name, ar_object.id)
          {html: {render: "/catalyst/main/new"}}
        else
          code_block_formats
        end
      end

      def code_block_formats
        argument = (action.route_type.to_s == "collection") ? ar_object : controller.instance_variable_get(:@response_object)
        response_object = action.code_block.call(argument)
        if response_object.is_a?(Hash) || response_object.is_a?(Array) || response_object.is_a?(ActiveRecord::Relation)
          formats = {json: {json: response_object}}
          formats[:html] = {json: response_object, content_type: "application/json"} if action.route_type.to_s == "collection"
          return formats.tap { notify_action(succeeded_ids: record_ids(ar_object)) }
        end
        if response_object.errors.empty?
          return code_block_success_formats(response_object).tap { notify_action(succeeded_ids: record_ids(response_object)) }
        end

        parent_action = ::Catalyst::Models::CustomAction.find_by(model, name: action.parent)
        formats = if parent_action&.display_type == :form_page
          code_block_form_page_failure_formats(response_object)
        else
          code_block_failure_formats(response_object)
        end
        notify_failure(response_object.errors.full_messages)
        formats
      rescue => e
        code_block_error_formats(e).tap { notify_failure([e.message]) }
      end

      def notify_failure(messages)
        failed_ids = record_ids(ar_object)
        notify_action(failed_ids:, errors: messages.map { |message| {ids: failed_ids, message:} })
      end

      # Collection actions work on a relation or a filtered result, which has no id of its own.
      def record_ids(object) = Array(object.try(:id))

      def code_block_success_formats(response_object)
        redirection_url = if action.redirect_to.present?
          custom_action_redirection_url(response_object)
        elsif action.parent.present?
          Catalyst::Models::CustomAction.find_by(model, name: action.parent).parent_path
        end
        show_path = (ct_path(:show, model, response_object.id) if catalyst.respond_to?(:"ct_show_#{model.singular_route_key}_path"))
        configured_url = current_action.redirection_url.presence || action.redirection_url.presence || redirection_url.presence
        redirect_url = configured_url || safe_return_path(request.referrer) || show_path
        allow_other_host = configured_url.present?
        success_alert = alert_hash(action.success_message.call(ar_object), :success_message)
        flash_alerts = [{
          type: :success,
          header: success_alert&.dig(:header),
          message: success_alert&.dig(:body),
          icon: success_alert&.dig(:icon) || "fa fa-check-circle"
        }]
        {
          html: {flash_alerts:, redirect_to: "#{redirect_url}#{row_anchor}", allow_other_host:},
          turbo_stream: {flash_alerts:, redirect_to: "#{redirect_url}#{row_anchor}", allow_other_host:, status: :see_other}
        }
      end

      def code_block_form_page_failure_formats(response_object)
        message = response_object.errors.full_messages.join(", ")
        ar_object.errors.add(:base, message)
        {html: {render: "/catalyst/main/new", status: :unprocessable_entity}}
      end

      def code_block_failure_formats(response_object)
        error_alert = alert_hash(action.error_message.call(ar_object, response_object.errors), :error_message)
        alert = {
          type: :error,
          header: error_alert&.dig(:header),
          message: error_alert&.dig(:body) || error_list(response_object.errors.full_messages),
          icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
        }
        code_block_error_response(alert)
      end

      def code_block_error_formats(err)
        error_alert = alert_hash(action.error_message.call(ar_object, err), :error_message)
        alert = {
          type: :error,
          header: error_alert&.dig(:header),
          message: error_list([error_alert&.dig(:body) || err.message]),
          icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
        }
        code_block_error_response(alert)
      end

      def code_block_error_response(alert)
        {
          html: {flash_alerts: [alert], redirect_to: "#{request.referrer}#{row_anchor}"},
          turbo_stream: modal_alerts_format([alert])
        }
      end

      def custom_action_redirection_url(response_object)
        redirect_to = action.redirect_to.call(ar_object)
        Catalyst::Engine.mount_path +
          "/#{model.route_key}/" +
          redirect_to&.gsub(":id", response_object&.id.to_s)
            &.gsub(":parent_id", ar_object&.id.to_s)
      end

      def row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ""
    end
  end
end
