module CmAdmin
  module Actions
    class Create < Base
      def call
        if progressive_form?
          record = progressive_form_params(params)
          return Result.new(ar_object: record, progressive: true)
        end

        Result.new(ar_object: prepare_resource(ar_model.new(resource_params)))
      end
    end
  end
end
