module CmAdmin
  module Actions
    class New < Base
      def call
        prepare_progressive_form
        ar_object = prepare_resource(ar_model.new(progressive_form_state))
        Result.new(ar_object: restore_progressive_errors(ar_object))
      end
    end
  end
end
