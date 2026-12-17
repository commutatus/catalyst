module Catalyst
  module Actions
    class CustomActionModal < Base
      def call
        modal_action = Catalyst::Models::Action.find_by(model, name: params[:action_name])
        return head(:not_found) unless modal_action

        Catalyst::Authorization.authorize!(model.name, model.ar_model, modal_action.name, missing: :deny)
        assign_instance_variable(:@current_action, modal_action)
        assign_instance_variable(:@ar_object, fetch_ar_object(scoped_model(modal_action), params[:id], action_name: modal_action.name))
        modal_partial = if modal_action.name == "destroy"
          {partial: "/layouts/destroy_action_modal",
           locals: {ar_object:, from_action: "custom_action_modal", current_action: modal_action}}
        else
          {partial: "/layouts/custom_action_modal", locals: {custom_action: modal_action, ar_object:}}
        end
        respond(turbo_stream: {stream: {action: :update, target: "custom-action-modal-container", **modal_partial}})
      end

      private

      def scoped_model(modal_action)
        Catalyst::Authorization.policy_scope(model.name, modal_action.name)
      end
    end
  end
end
