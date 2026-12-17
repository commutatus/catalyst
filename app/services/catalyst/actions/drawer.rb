module Catalyst
  module Actions
    class Drawer < Base
      DRAWER_ACTIONS = %w[show edit new].freeze

      def call
        return Result.new if model.blank?

        action_name = params[:action_name].presence || "new"
        drawer_action = Catalyst::Models::Action.find_by(model, name: action_name) if DRAWER_ACTIONS.include?(action_name)
        return head(:not_found) unless drawer_action

        Catalyst::Authorization.authorize!(model.name, model.ar_model, action_name, missing: :deny)
        assign_instance_variable(:@action, drawer_action)
        assign_instance_variable(:@current_action, drawer_action)
        drawer = (action_name == "new") ? new_record_drawer(drawer_action) : existing_record_drawer(drawer_action)
        respond(html: drawer, turbo_stream: {stream: {action: :update, target: "ct-drawer-container", **drawer}})
      end

      private

      def existing_record_drawer(drawer_action)
        assign_instance_variable(:@ar_object, fetch_ar_object(reachable_records(params[:action_name]), params[:ar_object_id], action_name: params[:action_name]))
        Catalyst::Authorization.ensure_offered!(drawer_action, ar_object)
        assign_instance_variable(:@alerts, drawer_action.alerts)
        return {partial: "layouts/drawer_show"} if params[:action_name] == "show"

        {partial: "layouts/drawer_form", locals: {drawer_title: drawer_action.page_title}}
      end

      def new_record_drawer(drawer_action)
        assign_instance_variable(:@ar_object, model.ar_model.new)
        set_parent_association_from_drawer
        {partial: "layouts/drawer_form", locals: {drawer_title: drawer_action.page_title.presence || "New #{model.formatted_name}",
                                                  from_field_id: params[:from_field_id], field_name: params[:field_name]}}
      end
    end
  end
end
