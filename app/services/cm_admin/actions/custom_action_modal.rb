module CmAdmin
  module Actions
    class CustomActionModal < Base
      Result = Struct.new(:ar_object, :action, :destroy, keyword_init: true)

      def call
        scoped_model = "CmAdmin::#{model.name}Policy#{params[:action_name].classify}Scope".constantize.new(Current.user,
                                                                                                           model.name.constantize).resolve
        Result.new(ar_object: controller.send(:fetch_ar_object, scoped_model, params[:id]),
                   action: CmAdmin::Models::Action.find_by(model, name: params[:action_name]),
                   destroy: params[:action_name] == 'destroy')
      end
    end
  end
end
