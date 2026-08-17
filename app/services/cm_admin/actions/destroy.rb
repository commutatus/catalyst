module CmAdmin
  module Actions
    class Destroy < Base
      def call
        ar_object = fetch_ar_object(params[:id])
        redirect_url = destroy_redirect_url
        prepare_resource(ar_object)
        success = ar_object.destroy
        error_message = if success
                          nil
                        elsif ar_object.errors.full_messages.any?
                          ar_object.errors.full_messages.join(', ')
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
        cm_bc = referrer_query['cm_bc'] || {}
        model = controller.instance_variable_get(:@model)
        cm_admin = controller.send(:cm_admin)

        if params[:from_action] == 'show' && cm_bc['model'].present? && cm_bc['id'].present? && cm_bc['associated'].present?
          cm_admin.send("cm_#{cm_bc['associated'].pluralize}_#{cm_bc['model']}_path", cm_bc['id'])
        elsif params[:from_action] == 'show'
          cm_admin.send("cm_index_#{model.name.underscore}_path")
        else
          controller.request.referrer || cm_admin.send("cm_index_#{model.name.underscore}_path")
        end
      end
    end
  end
end
