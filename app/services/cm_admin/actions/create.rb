module CmAdmin
  module Actions
    class Create < Base
      def call
        Result.new(ar_object: prepare_resource(ar_model.new(resource_params)))
      end
    end
  end
end
