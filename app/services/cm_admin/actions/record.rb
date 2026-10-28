module CmAdmin
  module Actions
    class Record < Base
      def call
        ar_object = if %w[show history].include?(action.name)
          # Authorize the actual record (not the model class) before the
          # fail-closed scope runs, so a denied user gets the access-denied
          # response instead of a 404, and record-aware policies keep working.
          record = fetch_ar_object(model.name.constantize, params[:id])
          authorize_with_policy(record)

          scoped_model = "CmAdmin::#{model.name}PolicyShowScope".constantize.new(Current.user, model.name.constantize).resolve
          fetch_ar_object(scoped_model, params[:id])
        else
          controller.instance_variable_get(:@ar_object)
        end
        Result.new(ar_object: prepare_resource(ar_object))
      end
    end
  end
end
