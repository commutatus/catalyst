module Catalyst
  module Actions
    class CustomActionModal < Base
      def call
        modal_action = Catalyst::Models::Action.find_by(model, name: params[:action_name])
        return head(:not_found) unless modal_action

        Catalyst::Authorization.authorize!(model.name, model.ar_model, modal_action.name, missing: :deny)
        assign_instance_variable(:@current_action, modal_action)
        assign_instance_variable(:@ar_object, fetch_ar_object(reachable_records(modal_action.name), params[:id], action_name: modal_action.name))
        Catalyst::Authorization.ensure_offered!(modal_action, ar_object)
        modal_partial = if modal_action.name == "destroy"
          {partial: "/layouts/destroy_action_modal",
           locals: {ar_object:, from_action: "custom_action_modal", current_action: modal_action}}
        else
          {partial: "/layouts/custom_action_modal", locals: {custom_action: modal_action, ar_object:}}
        end
        respond(turbo_stream: {stream: {action: :update, target: "custom-action-modal-container", **modal_partial}})
      end
    end
  end
end
