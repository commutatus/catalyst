module CmAdmin
  module Actions
    class Index < Base
      Result = Struct.new(:records, :ar_object, :filters, :applied_filter_params, :redirect_url, keyword_init: true)

      def call
        controller.send(:authorize_with_policy, controller.instance_variable_get(:@ar_object))
        records = policy_scope
        records = records.includes(action.eager_load_associations) if action.eager_load_associations.present?
        records = controller.send(:apply_scopes, records)
        controller.send(:assign_user_cm_index_preferences, model.name) if model.present?
        applied_filter_params = model.filter_params(params, action:)

        Result.new(
          records:,
          ar_object: filtered_object(records, applied_filter_params),
          filters: action.filters,
          applied_filter_params:,
          redirect_url: filter_redirect(applied_filter_params)
        )
      end

      private

      def policy_scope
        "CmAdmin::#{model.name}PolicyIndexScope".constantize.new(Current.user, model.name.constantize).resolve
      end

      def filtered_object(records, applied_filter_params)
        if params[:view_type] == 'kanban'
          controller.send(:kanban_filter_by, params, records, model.filter_params(params), is_turbo_stream: controller.request.format.turbo_stream?)
        else
          controller.send(:filter_by, params, records, filter_params: applied_filter_params)
        end
      end
    end
  end
end
