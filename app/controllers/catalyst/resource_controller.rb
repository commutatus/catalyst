module Catalyst
  class ResourceController < ApplicationController
    include Pundit::Authorization
    include Catalyst::ActionRunner
    include Catalyst::ApplicationHelper
    include Catalyst::ViewHelpers
    include Catalyst::ProgressiveFormHelper

    helper Catalyst::ViewHelpers
    helper ::LocalTimeHelper

    before_action :set_current_user_permission
    before_action :set_current_request_context
    after_action :reset_audit_context

    def cm_index(params) = run_action(Catalyst::Actions::Index, params, name: "index")

    def cm_dashboard(params) = run_action(Catalyst::Actions::Dashboard, params, name: action_name)

    def cm_dashboard_widget = run_action(Catalyst::Actions::DashboardWidget, params)

    def cm_show(params) = run_action(Catalyst::Actions::Show, params, name: "show")

    def cm_new(params) = run_action(Catalyst::Actions::New, params, name: "new")

    def cm_edit(params) = run_action(Catalyst::Actions::Edit, params, name: "edit")

    def cm_update(params) = run_action(Catalyst::Actions::Update, params, name: "edit")

    def cm_create(params) = run_action(Catalyst::Actions::Create, params, name: "new")

    def cm_destroy(params) = run_action(Catalyst::Actions::Destroy, params, name: "destroy")

    def cm_import(params) = run_action(Catalyst::Actions::Import, params)

    def import_form = run_action(Catalyst::Actions::ImportForm, params)

    def cm_bulk_action(params) = run_action(Catalyst::Actions::Bulk, params)

    def cm_history(params) = run_action(Catalyst::Actions::History, params, name: "history")

    def cm_custom_action(params) = run_action(Catalyst::Actions::CustomAction, params)

    def cm_mentions(params) = run_action(Catalyst::Actions::Mentions, params, name: "mentions")

    def custom_action_modal = run_action(Catalyst::Actions::CustomActionModal, params)

    def fetch_drawer = run_action(Catalyst::Actions::Drawer, params)

    def row_actions = run_action(Catalyst::Actions::RowActions, params)

    def list_ct_page_view = run_action(Catalyst::Actions::PageViews::List, params)

    def create_ct_page_view = run_action(Catalyst::Actions::PageViews::Create, params)

    def update_ct_page_view = run_action(Catalyst::Actions::PageViews::Update, params)

    def destroy_ct_page_view = run_action(Catalyst::Actions::PageViews::Destroy, params)

    def duplicate_ct_page_view = run_action(Catalyst::Actions::PageViews::Duplicate, params)

    private

    def current_model
      @current_model ||= Model.find_by_singular_route_key(controller_name)
    end

    def set_current_request_context
      Catalyst::Current.user_agent = request.user_agent
      Catalyst::Current.ip_address = request.remote_ip
      Catalyst::Current.request_id = request.request_id
      Catalyst::Current.referrer = request.referer
      Catalyst::Current.request_params = request.params
    end

    def reset_audit_context
      Catalyst::Current.action_type = nil
      Catalyst::Current.action_name = nil
    end

    def set_current_user_permission = Catalyst::Authorization.load_permissions
  end
end
