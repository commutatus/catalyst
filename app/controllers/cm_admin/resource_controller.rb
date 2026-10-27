module CmAdmin
  class ResourceController < ApplicationController
    include Pundit::Authorization
    include Pagy::Backend
    include CmAdmin::ApplicationHelper
    include CmAdmin::ViewHelpers
    include CmAdmin::CtPageViews

    helper CmAdmin::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission
    before_action :set_current_request_context
    after_action :reset_audit_context

    def cm_index(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "index")
      @alerts = @current_action.alerts
      result = CmAdmin::Actions::Index.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @filters = result.filters
      @applied_filter_params = result.applied_filter_params
      return redirect_to result.redirect_url if result.redirect_url

      @ar_object = result.ar_object

      respond_to do |format|
        if params[:view_type] == "kanban"
          if turbo_frame_request?
            format.html { render partial: "/cm_admin/main/kanban" }
          else
            format.turbo_stream { render "/cm_admin/main/#{action_name}" }
            format.html { render "/cm_admin/main/#{action_name}" }
          end
        elsif params[:view_type] == "card"
          if turbo_frame_request?
            format.html { render partial: "/cm_admin/main/card" }
          else
            format.html { render "/cm_admin/main/#{action_name}" }
          end
        elsif turbo_frame_request?
          format.html { render partial: "/cm_admin/main/table" }
        else
          format.html { render "/cm_admin/main/#{action_name}" }
        end
      end
    end

    def cm_dashboard(params)
      dashboard_action_name = action_name
      @current_action = CmAdmin::Models::Action.find_by(@model, name: dashboard_action_name)
      @alerts = @current_action.alerts
      result = CmAdmin::Actions::Dashboard.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @applied_filter_params = result.applied_filter_params
      return redirect_to result.redirect_url if result.redirect_url

      @ar_object = result.ar_object
      respond_to do |format|
        if turbo_frame_request? || request.xhr?
          format.html { render partial: "/cm_admin/main/dashboard_container" }
        else
          format.html { render "/cm_admin/main/dashboard" }
        end
      end
    end

    def cm_dashboard_widget
      @model = Model.find_by({ name: controller_name.classify })
      return head :not_found if @model.blank?

      dashboard_action_name = params[:dashboard_action_name].presence || action_name
      @current_action = CmAdmin::Models::Action.find_by(@model, name: dashboard_action_name)
      return head :not_found if @current_action.blank?

      actions_service.authorize_with_policy

      @ar_object = actions_service.load_dashboard_records
      @widget = dashboard_widgets.find { |widget| dashboard_widget_id(widget) == params[:widget_id] }

      return head :not_found unless @widget

      render partial: "/cm_admin/main/dashboard_widget"
    end

    def cm_show(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "show")
      result = CmAdmin::Actions::Record.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object
      @alerts = @current_action.alerts
      respond_to do |format|
        if request.xhr?
          format.html { render partial: "/cm_admin/main/show_content", locals: { via_xhr: true } }
        else
          format.html { render "/cm_admin/main/" + action_name }
        end
        format.json { render json: @ar_object.to_builder.target! }
      end
    end

    def cm_new(_params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "new")
      result = CmAdmin::Actions::New.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      return redirect_to result.redirect_url if result.redirect_url

      @ar_object = result.ar_object
      @alerts = @current_action.alerts
      respond_to { |format| format.html { render "/cm_admin/main/" + action_name } }
    end

    def cm_edit(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "edit")
      result = CmAdmin::Actions::Edit.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      return redirect_to result.redirect_url if result.redirect_url

      @ar_object = result.ar_object
      @alerts = @current_action.alerts
      respond_to { |format| format.html { render "/cm_admin/main/" + action_name } }
    end

    def cm_update(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "edit")
      set_audit_context(action_type: "default", action_name: "update")
      result = CmAdmin::Actions::Update.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object

      actions_service.resource_responder
    end

    def cm_create(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "new")
      set_audit_context(action_type: "default", action_name: "create")
      result = CmAdmin::Actions::Create.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object

      actions_service.resource_responder
    end

    def cm_destroy(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "destroy")
      set_audit_context(action_type: "default", action_name: "destroy")
      result = CmAdmin::Actions::Destroy.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object
      respond_to do |format|
        if result.success
          format.html { redirect_to result.redirect_url, flash: { success: "#{@model.formatted_name} was deleted" } }
        elsif params[:from_action] == "show"
          show_url = cm_admin.send(:"cm_show_#{@model.name.underscore}_path", @ar_object.id)
          format.html do
            redirect_to show_url,
                        flash: { custom_action_error: render_alert_flash(
                          header: "#{@model.formatted_name} Deletion Failed",
                          body: result.error_message,
                          icon: "fa fa-exclamation-triangle"
                        ) }
          end
        else
          format.html { redirect_to result.redirect_url, alert: result.error_message }
        end
      end
    end

    def cm_import(params)
      @model = Model.find_by({ name: controller_name.classify })
      result = CmAdmin::Actions::Import.new(action: @model.current_action, ar_model: @model.ar_model, params:, controller: self).call
      respond_to do |format|
        if result.success
          format.html do
            redirect_to cm_admin.send(:cm_show_ct_file_import_path, result.ar_object.id),
                        flash: { success: "Your import is queued, it will be processed soon!" }
          end
        else
          format.html do
            redirect_back fallback_location: cm_admin.send(:"cm_index_#{@model.name.underscore}_path"),
                          flash: { success: "Your import is successfully queued." }
          end
        end
      end
    end

    def import_form
      @model = Model.find_by({ name: controller_name.classify })
      result = CmAdmin::Actions::Import.new(action: nil, ar_model: @model.ar_model, params:, controller: self).form
      @current_action = @action = result.action
      @importer = result.importer
      @submit_button_text = result.submit_button_text
      @ar_object = result.ar_object
      respond_to do |format|
        format.html { render "/cm_admin/main/import" }
      end
    end

    def cm_bulk_action(params)
      @model = Model.find_by({ name: controller_name.classify })
      set_audit_context(action_type: @action.action_type.to_s, action_name: @action.name)
      result = CmAdmin::Actions::Bulk.new(action: @action, ar_model: @model.ar_model, params:, controller: self).call
      successful_records = result.successful_records
      failed_records = result.failed_records
      redirect_url = result.redirect_url
      action_name = result.action_name
      execution_mode = result.execution_mode

      success_attributes = nil
      if successful_records.present? || (execution_mode == :bulk && failed_records.blank?)
        success_attributes = bulk_action_alert_attributes(
          records: successful_records, type: :success, action_name:, execution_mode:
        )
      end
      error_attributes = bulk_action_alert_attributes(records: failed_records, type: :error) if failed_records.present?

      respond_to do |format|
        format.html do
          set_alert(**success_attributes) if success_attributes
          set_alert(**error_attributes) if error_attributes
          redirect_to redirect_url.to_s
        end
        format.json do
          if error_attributes
            payload = {
              status: 'error',
              error_header: error_attributes[:header].presence || "#{@action.formatted_name} was unsuccessful",
              message: error_attributes[:message],
              error_icon: error_attributes[:icon]
            }
            if success_attributes
              payload.merge!(
                status: 'partial_success',
                success_header: success_attributes[:header].presence || "#{@action.formatted_name} was successful",
                success_message: success_attributes[:message],
                success_icon: success_attributes[:icon]
              )
            end
            render json: payload, status: :unprocessable_entity
          else
            set_alert(**success_attributes) if success_attributes
            render json: { status: 'success', redirect_url: redirect_url.to_s }
          end
        end
      end
    end

    def cm_history(_params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "history")
      result = CmAdmin::Actions::Record.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object
      respond_to do |format|
        format.html { render "/cm_admin/main/history" }
      end
    end

    def cm_custom_method(params)
      @current_action = @action
      set_audit_context(action_type: @action.action_type.to_s, action_name: @action.name)
      result = CmAdmin::Actions::CustomMethod.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      return if result.performed

      @ar_object = result.ar_object
      @alerts = @current_action.alerts
      respond_to { |format| respond_for_custom_method(format, params) }
    end

    def cm_mentions(params)
      @current_action = CmAdmin::Models::Action.find_by(@model, name: "mentions")
      result = CmAdmin::Actions::Mentions.new(action: @current_action, ar_model: @model.ar_model, params:, controller: self).call
      @applied_filter_params = result.applied_filter_params
      @ar_object = result.ar_object

      respond_to do |format|
        format.html { render partial: "cm_admin/main/mentions_list", collection: @ar_object.data, as: :mention_model_record }
      end
    end

    def custom_action_modal
      @model = Model.find_by({ name: controller_name.classify })
      result = CmAdmin::Actions::CustomActionModal.new(action: nil, ar_model: @model.ar_model, params:, controller: self).call
      @ar_object = result.ar_object
      @current_action = result.action
      modal_partial = if result.destroy
                        { partial: "/layouts/destroy_action_modal",
                          locals: { ar_object: @ar_object,
                                    from_action: "custom_action_modal",
                                    current_action: @current_action } }
                      else
                        { partial: "/layouts/custom_action_modal",
                          locals: { custom_action: @current_action,
                                    ar_object: @ar_object } }
                      end

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("custom-action-modal-container", **modal_partial)
        end
      end
    end

    def fetch_drawer
      @model = Model.find_by({ name: controller_name.classify })
      return if @model.blank?

      result = CmAdmin::Actions::Drawer.new(action: nil, ar_model: @model.ar_model, params:, controller: self).call
      @action = result.action
      @ar_object = result.ar_object
      @drawer_parent_id = result.drawer_parent_id
      if result.new_record
        render partial: "layouts/drawer_form", locals: { drawer_title: result.drawer_title, from_field_id: params[:from_field_id],
                                                         field_name: params[:field_name] }
      elsif params[:action_name] == "show"
        @alerts = @action.alerts
        render partial: "layouts/drawer_show"
      else
        @alerts = @action.alerts
        render partial: "layouts/drawer_form", locals: { drawer_title: result.drawer_title }
      end
    end

    def row_actions
      @model = Model.find_by({ name: controller_name.classify })
      return render json: { error: "Model not found" }, status: :not_found if @model.blank?

      @ar_object = actions_service.fetch_ar_object(@model.ar_model, params[:id])
      referrer = params[:referrer]
      cm_bc = begin
        referrer_query = referrer.present? ? URI.parse(referrer).query : nil
        referrer_query.present? ? Rack::Utils.parse_nested_query(referrer_query)["cm_bc"] : nil
      rescue URI::InvalidURIError
        nil
      end
      locals = { cm_model: @model, ar_object: @ar_object, is_kanban_view: params[:is_kanban_view] == "true",
                 referrer: referrer, cm_bc: cm_bc }
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(
            "row-actions-#{@ar_object.id}",
            partial: "cm_admin/main/row_action_items",
            locals: locals
          )
        end
      end
    rescue ActiveRecord::RecordNotFound
      render json: { error: "Record not found" }, status: :not_found
    end

    def set_alert(type:, header:, message:, icon:)
      raise ArgumentError, "Invalid alert type" unless %i[success error].include?(type)

      status = type == :success ? "successful" : "unsuccessful"
      alert_header = header.presence || "#{@action&.formatted_name || 'Action'} was #{status}"
      if @action.alert_type&.to_sym == :banner
        flash[:"custom_action_#{type}"] = render_alert_flash(header: alert_header, body: message, icon:)
      else
        flash_type = type == :success ? :success : :alert
        flash[flash_type] = set_flash_alert_content(header: alert_header, message:, icon:)
      end
    end

    def set_flash_alert_content(header:, message: nil, icon: nil)
      content = "<div>"
      content += "<span class='mr-2 me-2'><i class='#{icon}'></i></span>"
      content += "<span>#{header}</span>"
      content += "<div>#{message}</div>" if message.present?
      content += "</div>"
      content.html_safe
    end

    def bulk_action_alert_attributes(records:, type:, action_name: nil, execution_mode: nil)
      if type == :success
        default_message = if execution_mode == :bulk
                            "Your #{action_name} was processed successfully"
                          else
                            "#{records.size} rows were processed successfully"
                          end
        message_alert = @action.success_message.call(records).presence
        message = message_alert&.dig(:body) || default_message
        default_icon = 'fa fa-check-circle'
      else
        failed_errors = records.map { |r| "<li>#{r.formatted_error_message}</li>" }.join
        failed_count = records.sum { |r| r.failed_id.is_a?(Array) ? r.failed_id.size : 1 }
        default_message = "<div>#{failed_count} #{'row'.pluralize(failed_count)} #{failed_count == 1 ? 'was' : 'were'} unsuccessful</div><ul>#{failed_errors}</ul>"
        message_alert = @action.error_message.call(records).presence
        message = message_alert&.dig(:body).presence || default_message
        default_icon = 'fa fa-circle-xmark'
      end
      {
        type:,
        header: message_alert&.dig(:header),
        message:,
        icon: message_alert&.dig(:icon) || default_icon
      }
    end

    private

    private :set_alert, :set_flash_alert_content, :bulk_action_alert_attributes

    def actions_service
      @actions_service ||= CmAdmin::Actions::Base.new(action: @current_action || @action, ar_model: @model&.ar_model,
                                                      params:, controller: self)
    end

    def set_current_request_context
      CmCurrent.user_agent = request.user_agent
      CmCurrent.ip_address = request.remote_ip
      CmCurrent.request_id = request.request_id
      CmCurrent.referrer = request.referer
      CmCurrent.request_params = request.params
    end

    def set_audit_context(action_type:, action_name:)
      CmCurrent.action_type = action_type
      CmCurrent.action_name = action_name
    end

    def reset_audit_context
      CmCurrent.action_type = nil
      CmCurrent.action_name = nil
    end

    def set_current_user_permission
      cm_role = Current.user.cm_role
      return unless cm_role.present?

      cm_permissions = Rails.cache.fetch("cm_permissions:#{cm_role.cache_key_with_version}", expires_in: 1.day) do
        cm_role.cm_permissions
      end
      CmCurrent.user_permissions = cm_permissions || []
    end

    def respond_for_custom_method(format, params)
      return unless %i[custom tab].include?(@action.action_type)

      if @action.child_records
        respond_with_child_records(format)
      elsif @action.display_type == :page
        respond_with_page(format)
      elsif @action.display_type == :form_page
        respond_with_form_page(format)
      else
        respond_with_code_block(format, params)
      end
    end

    def respond_with_child_records(format)
      if turbo_frame_request? || request.xhr?
        format.html { render partial: "/cm_admin/main/associated_table" }
      else
        format.html { render @action.layout }
      end
    end

    def respond_with_page(format)
      format.html { render @action.partial, layout: @action.layout || "cm_admin" }
    end

    def respond_with_form_page(format)
      @action.parent_path = if @action.parent == "index"
                              cm_admin.send(:"cm_index_#{@action.model_name.underscore}_path", nil)
                            else
                              cm_admin.send(:"cm_#{@action.parent}_#{@action.model_name.underscore}_path",
                                            @ar_object.id)
                            end
      format.html { render "/cm_admin/main/new" }
    end

    def respond_with_code_block(format, params)
      response_object = @action.code_block.call(@response_object)

      return format.json { render json: response_object } if response_object.is_a?(Hash) || response_object.is_a?(Array)

      return respond_for_success_custom_method_block(format, params, response_object) if response_object.errors.empty?

      parent_action = ::CmAdmin::Models::CustomAction.find_by(@model, name: @action.parent)
      if parent_action&.display_type == :form_page
        respond_for_failure_custom_method_form_page(format, response_object)
      else
        respond_for_failure_custom_method(format, params, response_object)
      end
    rescue StandardError => e
      handle_and_respond_for_custom_method_errors(format, params, e)
    end

    def respond_for_success_custom_method_block(format, params, response_object)
      redirection_url = if @action.redirect_to.present?
                          build_custom_method_redirection_url(response_object)
                        elsif @action.parent.present?
                          CmAdmin::Models::CustomAction.find_by(@model, name: @action.parent).parent_path
                        end
      show_path = if cm_admin.respond_to?(:"cm_show_#{@model.name.underscore}_path")
                    cm_admin.send(:"cm_show_#{@model.name.underscore}_path", response_object.id)
                  end
      redirect_url = @current_action.redirection_url.presence ||
                     @action.redirection_url.presence ||
                     redirection_url.presence ||
                     request.referrer ||
                     show_path
      success_alert = @action.success_message.call(@ar_object).presence
      set_alert(
        type: :success,
        header: success_alert&.dig(:header),
        message: success_alert&.dig(:body),
        icon: success_alert&.dig(:icon) || "fa fa-check-circle"
      )
      row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ""
      format.html { redirect_to "#{redirect_url}#{row_anchor}", allow_other_host: true }
      format.json { render json: { status: "success", redirect_url: "#{redirect_url}#{row_anchor}" } }
    end

    def respond_for_failure_custom_method_form_page(format, response_object)
      @ar_object.errors.add(:base, response_object.errors.full_messages.join(", "))
      format.html { render "/cm_admin/main/new" }
      format.json do
        render json: { status: "error", message: response_object.errors.full_messages.join(", ") },
               status: :unprocessable_entity
      end
    end

    def respond_for_failure_custom_method(format, params, response_object)
      error_messages = response_object.errors.full_messages.map { |error_message| "<li>#{error_message}</li>" }.join
      error_alert = @action.error_message.call(@ar_object, response_object.errors).presence
      row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ""
      set_alert(
        type: :error,
        header: error_alert&.dig(:header),
        message: error_alert&.dig(:body) || "<ul>#{error_messages}</ul>",
        icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
      )
      format.html { redirect_to "#{request.referrer}#{row_anchor}" }
      format.json do
        render json: { status: 'error',
                       error_header: error_alert&.dig(:header),
                       message: error_alert&.dig(:body) || "<ul>#{error_messages}</ul>",
                       error_icon: error_alert&.dig(:icon) },
               status: :unprocessable_entity
      end
    end

    def build_custom_method_redirection_url(response_object)
      redirect_to = @action.redirect_to.call(@ar_object)
      CmAdmin::Engine.mount_path +
        "/#{@model.ar_model.model_name.route_key}/" +
        redirect_to&.gsub(":id", response_object&.id.to_s)
                   &.gsub(":parent_id", @ar_object&.id.to_s)
    end

    def handle_and_respond_for_custom_method_errors(format, params, err)
      error_alert = @action.error_message.call(@ar_object, err).presence
      error_msg = error_alert&.dig(:body) || err.message
      format.html do
        set_alert(
          type: :error,
          header: error_alert&.dig(:header),
          message: "<ul><li>#{error_msg}</li></ul>",
          icon: error_alert&.dig(:icon) || "fa-solid fa-circle-xmark"
        )
        row_anchor = params[:id].present? ? "#row-#{params[:id]}" : ""
        redirect_to "#{request.referrer}#{row_anchor}"
      end
      format.json do
        render json: { status: "error", message: error_msg }, status: :unprocessable_entity
      end
    end
  end
end
