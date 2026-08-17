module CmAdmin
  module Actions
    class CustomActionModal < Base
      Result = Struct.new(:ar_object, :action, :destroy, keyword_init: true)

      def call
        action = CmAdmin::Models::Action.find_by(model, name: params[:action_name])
        return Result.new(action:, destroy: false) unless action

        scope_class = "CmAdmin::#{model.name}Policy#{action.name.classify}Scope".safe_constantize
        scoped_model = scope_class&.new(Current.user, model.name.constantize)&.resolve || model.name.constantize
        Result.new(ar_object: controller.send(:fetch_ar_object, scoped_model, params[:id]),
                   action:,
                   destroy: action.name == 'destroy')
      end
    end
  end
end
