module CmAdmin
  class ResourceController < ApplicationController
    include Pundit::Authorization
    include CmAdmin::ActionRunner
    include CmAdmin::ApplicationHelper
    include CmAdmin::ViewHelpers
    include CmAdmin::ProgressiveFormHelper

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

    # Model actions (index, show, custom actions, ...) are looked up on the model when a request needs them,
    # instead of being defined as a method per action on each model's controller.
    def method_for_action(action_name)
      model_action(action_name) ? "run_model_action" : super
    end

    def run_model_action
      @model = current_model
      @model.params = params
      @action = model_action(action_name)
      @model.current_action = @action
      send(@action.controller_action_name, params)
    end

    def model_action(name)
      current_model && CmAdmin::Models::Action.find_by(current_model, name: name.to_s)
    end

    def current_model
      @current_model ||= Model.find_by(name: controller_name.classify)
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

    def set_current_user_permission = CmAdmin::Authorization.load_permissions
  end
end
