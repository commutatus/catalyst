module CmAdmin
  module Actions
    class Destroy < Base
      def call
        ar_object = fetch_ar_object(scoped_records_source, params[:id])
        redirect_url = destroy_redirect_url
        prepare_resource(ar_object)
        success = ar_object.destroy
        error_message = if success
          nil
        elsif ar_object.errors.full_messages.any?
          ar_object.errors.full_messages.join(", ")
        else
          "#{controller.instance_variable_get(:@model).formatted_name} could not be deleted"
        end
        Result.new(ar_object:, redirect_url:, success:, error_message:)
      end

      private

      def destroy_redirect_url
        referrer_query = if controller.request.referrer.present?
          Rack::Utils.parse_nested_query(URI.parse(controller.request.referrer).query)
        else
          {}
        end
        bc_chain = controller.send(:normalize_cm_bc, referrer_query["cm_bc"])
        last_entry = bc_chain.last || {}
        model = controller.instance_variable_get(:@model)

        if params[:from_action] == "show" && last_entry["model"].present? && last_entry["id"].present? && last_entry["associated"].present?
          ct_path(last_entry["associated"].pluralize, last_entry["model"], last_entry["id"])
        elsif params[:from_action] == "show"
          ct_path(:index, model)
        else
          controller.request.referrer || ct_path(:index, model)
        end
      end
    end
  end
end
