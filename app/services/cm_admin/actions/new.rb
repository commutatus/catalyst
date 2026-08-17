module CmAdmin
  module Actions
    class New < Base
      def call
        prepare_progressive_form
        return Result.new(redirect_url: controller.progressive_form_url(controller.saved_progressive_step_index)) if redirect_to_saved_step?

        Result.new(ar_object: prepare_resource(ar_model.new(controller.progressive_form_state)))
      end
    end
  end
end
