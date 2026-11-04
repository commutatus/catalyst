module CmAdmin
  class ResourceController < ApplicationController
    include Pundit::Authorization
    include CmAdmin::ApplicationHelper
    include CmAdmin::ViewHelpers

    helper CmAdmin::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission
    before_action :set_current_request_context
    after_action :reset_audit_context

    def cm_index(params) = run_action(CmAdmin::Actions::Index, params, name: "index")

    def cm_dashboard(params) = run_action(CmAdmin::Actions::Dashboard, params, name: action_name)

    def cm_dashboard_widget = run_action(CmAdmin::Actions::DashboardWidget, params)

    def cm_show(params) = run_action(CmAdmin::Actions::Show, params, name: "show")

    def cm_new(params) = run_action(CmAdmin::Actions::New, params, name: "new")

    def cm_edit(params) = run_action(CmAdmin::Actions::Edit, params, name: "edit")

    def cm_update(params) = run_action(CmAdmin::Actions::Update, params, name: "edit")

    def cm_create(params) = run_action(CmAdmin::Actions::Create, params, name: "new")

    def cm_destroy(params) = run_action(CmAdmin::Actions::Destroy, params, name: "destroy")

    def cm_import(params) = run_action(CmAdmin::Actions::Import, params)

    def import_form = run_action(CmAdmin::Actions::ImportForm, params)

    def cm_bulk_action(params) = run_action(CmAdmin::Actions::Bulk, params)

    def cm_history(params) = run_action(CmAdmin::Actions::History, params, name: "history")

    def cm_custom_action(params) = run_action(CmAdmin::Actions::CustomAction, params)

    def cm_mentions(params) = run_action(CmAdmin::Actions::Mentions, params, name: "mentions")

    def custom_action_modal = run_action(CmAdmin::Actions::CustomActionModal, params)

    def fetch_drawer = run_action(CmAdmin::Actions::Drawer, params)

    def row_actions = run_action(CmAdmin::Actions::RowActions, params)

    def list_ct_page_view = run_action(CmAdmin::Actions::PageViews::List, params)

    def create_ct_page_view = run_action(CmAdmin::Actions::PageViews::Create, params)

    def update_ct_page_view = run_action(CmAdmin::Actions::PageViews::Update, params)

    def destroy_ct_page_view = run_action(CmAdmin::Actions::PageViews::Destroy, params)

    def duplicate_ct_page_view = run_action(CmAdmin::Actions::PageViews::Duplicate, params)

    private

    def current_model
      @current_model ||= Model.find_by(name: controller_name.classify)
    end

    def set_alert(type:, header:, message:, icon:)
      raise ArgumentError, "Invalid alert type" unless %i[success error].include?(type)

      status = (type == :success) ? "successful" : "unsuccessful"
      alert_header = header.presence || "#{@action&.formatted_name || "Action"} was #{status}"
      if @action.alert_type&.to_sym == :banner
        flash[:"custom_action_#{type}"] = render_alert_flash(header: alert_header, body: message, icon:)
      else
        flash_type = (type == :success) ? :success : :alert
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

    def run_action(service_class, params, name: nil)
      @model ||= current_model
      @current_action = CmAdmin::Models::Action.find_by(@model, name:) if name
      service = service_class.new(action: @current_action || @action, ar_model: @model&.ar_model, params:, controller: self)
      render_result(service.call)
    end

    def render_result(result)
      return head(result.head) if result.head
      return redirect_to(result.redirect_url) if result.redirect_url
      return if result.formats.nil?

      respond_to do |format|
        result.formats.each { |type, options| format.public_send(type) { render_options(options) } }
      end
    end

    def render_options(options)
      options = options.respond_to?(:call) ? options.call : options.dup
      options.delete(:flash_alerts)&.each { |alert| set_alert(**alert) }
      options.delete(:banners)&.each { |key, banner| flash[key] = render_alert_flash(**banner) }
      stream = options.delete(:stream)
      if stream
        render turbo_stream: turbo_stream.public_send(stream[:action], stream[:target], **stream.except(:action, :target))
      elsif options.key?(:redirect_to)
        redirect_to options.delete(:redirect_to), **options
      elsif options.key?(:redirect_back_or_to)
        redirect_back_or_to options.delete(:redirect_back_or_to), **options
      else
        render(*Array(options.delete(:render)), **options)
      end
    end

    def set_current_request_context
      CmCurrent.user_agent = request.user_agent
      CmCurrent.ip_address = request.remote_ip
      CmCurrent.request_id = request.request_id
      CmCurrent.referrer = request.referer
      CmCurrent.request_params = request.params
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
  end
end
