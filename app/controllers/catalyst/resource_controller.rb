module Catalyst
  class ResourceController < ApplicationController
    include Catalyst::RequiresAuthentication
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

    def ct_index(params) = run_action(Catalyst::Actions::Index, params, name: "index")

    def ct_dashboard(params) = run_action(Catalyst::Actions::Dashboard, params, name: action_name)

    def ct_dashboard_widget = run_action(Catalyst::Actions::DashboardWidget, params)

    def ct_show(params) = run_action(Catalyst::Actions::Show, params, name: "show")

    def ct_new(params) = run_action(Catalyst::Actions::New, params, name: "new")

    def ct_edit(params) = run_action(Catalyst::Actions::Edit, params, name: "edit")

    def ct_update(params) = run_action(Catalyst::Actions::Update, params, name: "edit")

    def ct_create(params) = run_action(Catalyst::Actions::Create, params, name: "new")

    def ct_destroy(params) = run_action(Catalyst::Actions::Destroy, params, name: "destroy")

    def ct_import(params) = run_action(Catalyst::Actions::Import, params)

    def import_form = run_action(Catalyst::Actions::ImportForm, params)

    def ct_bulk_action(params) = run_action(Catalyst::Actions::Bulk, params)

    def ct_history(params) = run_action(Catalyst::Actions::History, params, name: "history")

    def ct_custom_action(params) = run_action(Catalyst::Actions::CustomAction, params)

    def ct_mentions(params) = run_action(Catalyst::Actions::Mentions, params, name: "mentions")

    def custom_action_modal = run_action(Catalyst::Actions::CustomActionModal, params)

    def fetch_drawer = run_action(Catalyst::Actions::Drawer, params)

    def row_actions = run_action(Catalyst::Actions::RowActions, params)

    def list_ct_page_view = run_action(Catalyst::Actions::PageViews::List, params)

    def create_ct_page_view = run_action(Catalyst::Actions::PageViews::Create, params)

    def update_ct_page_view = run_action(Catalyst::Actions::PageViews::Update, params)

    def destroy_ct_page_view = run_action(Catalyst::Actions::PageViews::Destroy, params)

    def duplicate_ct_page_view = run_action(Catalyst::Actions::PageViews::Duplicate, params)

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
      current_model && Catalyst::Models::Action.find_by(current_model, name: name.to_s)
    end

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
