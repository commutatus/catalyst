module CmAdmin
  module Actions
    class Update < Base
      def call
        ar_object = fetch_ar_object(scoped_records_source, params[:id])
        ar_object.assign_attributes(resource_params)
        ensure_within_permission_scope(ar_object)
        prepare_resource(ar_object)
        Result.new(ar_object:)
      end
    end
  end
end
