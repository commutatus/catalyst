module CmAdmin
  module Actions
    class New < Base
      def call
        prepare_progressive_form
        ar_object = ar_model.new(progressive_form_state)
        progressive_draft&.restore_attachments(ar_object)
        ar_object = prepare_resource(ar_object)
        Result.new(ar_object: restore_progressive_errors(ar_object))
      end
    end
  end
end
