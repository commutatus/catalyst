module Catalyst
  module Actions
    class Dashboard < Base
      def call
        authorize_with_policy
        applied_filter_params = model.filter_params(params, action:)
        records = model.ar_model
        records = apply_scopes(records) if action.scopes.present?
        records = Catalyst::Models::Filter.filtered_data(model.filter_params(params, action:), records, action.filters) if action.filters.present?
        assign_instance_variable(:@ar_object, records)

        redirect_url = filter_redirect(applied_filter_params)
        return redirect(redirect_url) if redirect_url

        assign_instance_variable(:@applied_filter_params, applied_filter_params)
        render_page do
          if turbo_frame_request? || request.xhr?
            {html: {partial: "/catalyst/main/dashboard_container"}}
          else
            {html: {render: "/catalyst/main/dashboard"}}
          end
        end
      end
    end
  end
end
