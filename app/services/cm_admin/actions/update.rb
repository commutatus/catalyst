module CmAdmin
  module Actions
    class Update < Base
      def call
        ar_object = fetch_ar_object(params[:id])
        attributes = if form_service.progressive_form?
                       form_service.progressive_form_attributes(params)
                     else
                       resource_params
                     end
        ar_object.assign_attributes(attributes)
        prepare_resource(ar_object) unless form_service.progressive_form?
        Result.new(ar_object:, progressive: form_service.progressive_form?)
      end
    end
  end
end
