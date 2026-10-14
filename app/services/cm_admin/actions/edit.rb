module CmAdmin
  module Actions
    class Edit < Base
      def call
        prepare_progressive_form
        ar_object = fetch_ar_object(ar_model, params[:id])
        ar_object.assign_attributes(progressive_form_state)
        Result.new(ar_object: restore_progressive_errors(prepare_resource(ar_object)))
      end
    end
  end
end
