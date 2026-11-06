module CmAdmin
  module Actions
    class CustomActionModal < Base
      def call
        modal_action = CmAdmin::Models::Action.find_by(model, name: params[:action_name])
        assign_instance_variable(:@current_action, modal_action)
        assign_instance_variable(:@ar_object, modal_action && fetch_ar_object(scoped_model(modal_action), params[:id]))
        modal_partial = if modal_action&.name == "destroy"
          {partial: "/layouts/destroy_action_modal",
           locals: {ar_object:, from_action: "custom_action_modal", current_action: modal_action}}
        else
          {partial: "/layouts/custom_action_modal", locals: {custom_action: modal_action, ar_object:}}
        end
        respond(turbo_stream: {stream: {action: :update, target: "custom-action-modal-container", **modal_partial}})
      end

      private

      def scoped_model(modal_action)
        scope_class = "CmAdmin::#{model.name}Policy#{modal_action.name.classify}Scope".safe_constantize
        scope_class&.new(Current.user, model.name.constantize)&.resolve || model.name.constantize
      end
    end
  end
end
