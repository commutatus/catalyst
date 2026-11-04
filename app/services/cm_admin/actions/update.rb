module CmAdmin
  module Actions
    class Update < Base
      def call
        ar_object = fetch_ar_object(scoped_records_source, params[:id])
        attributes = progressive_form? ? progressive_form_attributes(params) : resource_params
        ar_object.assign_attributes(attributes)
        ensure_within_permission_scope(ar_object)
        progressive_draft&.restore_attachments(ar_object)
        prepare_resource(ar_object) unless progressive_form?
        Result.new(ar_object:, progressive: progressive_form?)
      end
    end
  end
end
