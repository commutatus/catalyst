module CmAdmin
  module Actions
    class Edit < Base
      def call
        prepare_progressive_form
        return Result.new(redirect_url: controller.send(:progressive_form_url, controller.send(:saved_progressive_step_index))) if redirect_to_saved_step?

        ar_object = fetch_ar_object(params[:id])
        ar_object.assign_attributes(controller.send(:progressive_form_state))
        Result.new(ar_object: prepare_resource(ar_object))
      end
    end
  end
end
