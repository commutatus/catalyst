module CmAdmin
  module Actions
    class Edit < Base
      def call
        ar_object = fetch_ar_object(ar_model, params[:id])
        Result.new(ar_object: prepare_resource(ar_object))
      end
    end
  end
end
