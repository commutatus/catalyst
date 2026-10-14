module CmAdmin
  module Actions
    class Update < Base
      def call
        ar_object = fetch_ar_object(params[:id])
        attributes = if controller.send(:progressive_form?)
                       controller.send(:progressive_form_attributes, params)
                     else
                       resource_params
                     end
        ar_object.assign_attributes(attributes)
        prepare_resource(ar_object) unless controller.send(:progressive_form?)
        Result.new(ar_object:, progressive: controller.send(:progressive_form?))
      end
    end
  end
end
