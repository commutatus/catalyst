module CmAdmin
  module Actions
    class New < Base
      def call
        Result.new(ar_object: prepare_resource(ar_model.new))
      end
    end
  end
end
