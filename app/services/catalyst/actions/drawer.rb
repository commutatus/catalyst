module Catalyst
  module Actions
    class Drawer < Base
      def call
        return Result.new if model.blank?

        drawer = %w[show edit].include?(params[:action_name]) ? existing_record_drawer : new_record_drawer
        respond(html: drawer, turbo_stream: {stream: {action: :update, target: "ct-drawer-container", **drawer}})
      end

      private

      def existing_record_drawer
        drawer_action = Catalyst::Models::Action.find_by(model, name: params[:action_name])
        scoped_model = Catalyst::Authorization.policy_scope(model.name, params[:action_name])
        assign_instance_variable(:@action, drawer_action)
        assign_instance_variable(:@current_action, drawer_action)
        assign_instance_variable(:@ar_object, fetch_ar_object(scoped_model, params[:ar_object_id]))
        assign_instance_variable(:@alerts, drawer_action.alerts)
        return {partial: "layouts/drawer_show"} if params[:action_name] == "show"

        {partial: "layouts/drawer_form", locals: {drawer_title: drawer_action.page_title}}
      end

      def new_record_drawer
        drawer_action = Catalyst::Models::Action.find_by(model, name: "new")
        assign_instance_variable(:@action, drawer_action)
        assign_instance_variable(:@current_action, drawer_action)
        assign_instance_variable(:@ar_object, model.ar_model.new)
        set_parent_association_from_drawer
        {partial: "layouts/drawer_form", locals: {drawer_title: drawer_action.page_title.presence || "New #{model.formatted_name}",
                                                  from_field_id: params[:from_field_id], field_name: params[:field_name]}}
      end
    end
  end
end
