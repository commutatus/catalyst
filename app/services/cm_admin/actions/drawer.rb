module CmAdmin
  module Actions
    class Drawer < Base
      Result = Struct.new(:action, :ar_object, :drawer_parent_id, :new_record, :drawer_title, keyword_init: true)

      def call
        drawer_parent_id = (controller.send(:extract_parent_id_from_referer) if params[:from_field_id].present?)
        if %w[show edit].include?(params[:action_name])
          action = CmAdmin::Models::Action.find_by(model, name: params[:action_name])
          scoped_model = "CmAdmin::#{model.name}Policy::#{params[:action_name].capitalize}Scope".constantize.new(Current.user,
                                                                                                                 model.name.constantize).resolve
          Result.new(action:, ar_object: controller.send(:fetch_ar_object, scoped_model, params[:ar_object_id]),
                     drawer_parent_id:, new_record: false, drawer_title: action.page_title)
        else
          action = CmAdmin::Models::Action.find_by(model, name: 'new')
          ar_object = model.ar_model.new
          controller.instance_variable_set(:@ar_object, ar_object)
          controller.send(:set_parent_association_from_drawer) if drawer_parent_id.present?
          Result.new(action:, ar_object: controller.instance_variable_get(:@ar_object), drawer_parent_id:,
                     new_record: true, drawer_title: action.page_title.presence || "New #{model.formatted_name}")
        end
      end
    end
  end
end
