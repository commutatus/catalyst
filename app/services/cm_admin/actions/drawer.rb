module CmAdmin
  module Actions
    class Drawer < Base
      def call
        return Result.new if model.blank?

        respond(html: %w[show edit].include?(params[:action_name]) ? existing_record_drawer : new_record_drawer)
      end

      private

      def existing_record_drawer
        drawer_action = CmAdmin::Models::Action.find_by(model, name: params[:action_name])
        scoped_model = "CmAdmin::#{model.name}Policy::#{params[:action_name].capitalize}Scope".constantize.new(Current.user,
          model.name.constantize).resolve
        assign_instance_variable(:@action, drawer_action)
        assign_instance_variable(:@current_action, drawer_action)
        assign_instance_variable(:@ar_object, fetch_ar_object(scoped_model, params[:ar_object_id]))
        assign_instance_variable(:@alerts, drawer_action.alerts)
        return {partial: "layouts/drawer_show"} if params[:action_name] == "show"

        {partial: "layouts/drawer_form", locals: {drawer_title: drawer_action.page_title}}
      end

      def new_record_drawer
        drawer_action = CmAdmin::Models::Action.find_by(model, name: "new")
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
