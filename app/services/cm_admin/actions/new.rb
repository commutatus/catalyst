module CmAdmin
  module Actions
    class New < Base
      def call
        prepare_progressive_form
        return Result.new(redirect_url: form_service.form_url(form_service.saved_progressive_step_index)) if redirect_to_saved_step?

        Result.new(ar_object: prepare_resource(ar_model.new(form_service.progressive_form_state)))
      end
    end
  end
end
