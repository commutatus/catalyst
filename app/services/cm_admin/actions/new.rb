module CmAdmin
  module Actions
    class New < Base
      def call
        ar_object = prepare_resource(ar_model.new)
        prepare_progressive_form
        ar_object.assign_attributes(progressive_form_state)
        progressive_draft&.restore_attachments(ar_object)
        Result.new(ar_object:)
      end
    end
  end
end
