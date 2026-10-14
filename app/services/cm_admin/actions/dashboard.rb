module CmAdmin
  module Actions
    class Dashboard < Base
      Result = Struct.new(:ar_object, :applied_filter_params, :redirect_url, keyword_init: true)

      def call
        authorize_with_policy
        applied_filter_params = model.filter_params(params, action:)
        records = model.ar_model
        records = apply_scopes(records) if action.scopes.present?
        records = CmAdmin::Models::Filter.filtered_data(model.filter_params(params, action:), records, action.filters) if action.filters.present?

        Result.new(ar_object: records, applied_filter_params:, redirect_url: filter_redirect(applied_filter_params))
      end
    end
  end
end
