module CmAdmin
  module Actions
    class Record < Base
      def call
        ar_object = if action.name == 'show'
                      scoped_model = "CmAdmin::#{model.name}PolicyShowScope".constantize.new(Current.user, model.name.constantize).resolve
                      controller.send(:fetch_ar_object, scoped_model, params[:id])
                    else
                      controller.instance_variable_get(:@ar_object)
                    end
        Result.new(ar_object: prepare_resource(ar_object))
      end
    end
  end
end
