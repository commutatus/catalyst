module CmAdmin
  module Actions
    class Create < Base
      def call
        if progressive_form?
          record = progressive_form_params(params)
          return Result.new(ar_object: record, progressive: true)
        end

        ar_object = ar_model.new(resource_params)
        ensure_within_permission_scope(ar_object)
        Result.new(ar_object: prepare_resource(ar_object))
      end
    end
  end
end
