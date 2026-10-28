module CmAdmin
  module Actions
    class Update < Base
      def call
        ar_object = fetch_ar_object(ar_model, params[:id])
        ar_object.assign_attributes(resource_params)
        prepare_resource(ar_object)
        Result.new(ar_object:)
      end
    end
  end
end
