module CmAdmin
  module Actions
    class Edit < Base
      def call
        ar_object = prepare_resource(fetch_ar_object(scoped_records_source, params[:id]))
        prepare_progressive_form
        ar_object.assign_attributes(progressive_form_state)
        progressive_draft&.restore_attachments(ar_object)
        Result.new(ar_object:)
      end
    end
  end
end
