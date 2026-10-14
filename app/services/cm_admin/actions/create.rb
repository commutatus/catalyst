module CmAdmin
  module Actions
    class Create < Base
      def call
        if controller.send(:progressive_form?)
          controller.send(:progressive_form_params, params)
          return Result.new(ar_object: controller.instance_variable_get(:@ar_object), progressive: true)
        end

        Result.new(ar_object: prepare_resource(ar_model.new(resource_params)))
      end
    end
  end
end
