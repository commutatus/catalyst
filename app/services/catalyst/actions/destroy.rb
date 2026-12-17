module Catalyst
  module Actions
    class Destroy < Base
      def call
        set_audit_context(action_name: "destroy")
        ar_object = fetch_ar_object(reachable_records, params[:id], action_name: controller.action_name)
        Catalyst::Authorization.ensure_offered!(action, ar_object)
        redirect_url = destroy_redirect_url
        prepare_resource(ar_object)
        return respond(html: {redirect_to: redirect_url, flash: {success: "#{model.formatted_name} was deleted"}}) if ar_object.destroy

        error_message = ar_object.errors.full_messages.any? ? ar_object.errors.full_messages.join(", ") : "#{model.formatted_name} could not be deleted"
        html = if params[:from_action] == "show"
          {
            redirect_to: ct_path(:show, model, ar_object.id),
            banners: {custom_action_error: {header: "#{model.formatted_name} Deletion Failed", body: error_message, icon: "fa fa-exclamation-triangle"}}
          }
        else
          {redirect_to: redirect_url, alert: error_message}
        end
        respond(html:)
      end

      private

      def destroy_redirect_url
        bc_chain = normalize_ct_bc(ct_bc_from_url(request.referrer))
        last_entry = bc_chain.last || {}

        if params[:from_action] == "show" && last_entry["model"].present? && last_entry["id"].present? && last_entry["associated"].present?
          ct_path(last_entry["associated"].pluralize, last_entry["model"], last_entry["id"])
        elsif params[:from_action] == "show"
          ct_path(:index, model)
        else
          request.referrer || ct_path(:index, model)
        end
      end
    end
  end
end
