module CmAdmin
  module Actions
    class Index < Base
      Result = Struct.new(:records, :ar_object, :filters, :applied_filter_params, :redirect_url, keyword_init: true)

      def call
        authorize_with_policy(controller.instance_variable_get(:@ar_object))
        records = policy_scope
        records = records.includes(action.eager_load_associations) if action.eager_load_associations.present?
        records = apply_scopes(records)
        set_current_ct_page_view
        applied_filter_params = model.filter_params(params, action:)
        redirect_url = default_ct_page_view_url || filter_redirect(applied_filter_params)

        Result.new(
          records:,
          ar_object: (filtered_object(records, applied_filter_params) unless redirect_url),
          filters: action.filters,
          applied_filter_params:,
          redirect_url:
        )
      end

      private

      def policy_scope
        "CmAdmin::#{model.name}PolicyIndexScope".constantize.new(Current.user, model.name.constantize).resolve
      end

      def filtered_object(records, applied_filter_params)
        if params[:view_type] == "kanban"
          kanban_filter_by(params, records, model.filter_params(params), is_turbo_stream: controller.request.format.turbo_stream?)
        else
          filter_by(params, records, filter_params: applied_filter_params)
        end
      end
    end
  end
end
