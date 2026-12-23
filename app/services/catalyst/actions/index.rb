module Catalyst
  module Actions
    class Index < Base
      def call
        authorize_with_policy(ar_object)
        return head(:not_found) if params[:view_type] == "kanban" && !action.kanban?

        records = policy_scope
        records = records.lazy_preload(*action.eager_load_associations) if action.eager_load_associations.present?
        records = apply_scopes(records)
        set_current_ct_page_view
        applied_filter_params = model.filter_params(params, action:)
        redirect_url = default_ct_page_view_url || filter_redirect(applied_filter_params)
        return redirect(redirect_url) if redirect_url

        assign_instance_variable(:@ar_object, filtered_object(records, applied_filter_params))
        assign_instance_variable(:@filters, action.filters)
        assign_instance_variable(:@applied_filter_params, applied_filter_params)
        render_page do
          formats = {html: index_template}
          formats = {turbo_stream: index_template, **formats} if params[:view_type] == "kanban" && !turbo_frame_request?
          formats
        end
      end

      private

      def policy_scope
        Catalyst::Authorization.policy_scope(model.name, :index)
      end

      def filtered_object(records, applied_filter_params)
        if params[:view_type] == "kanban"
          kanban_filter_by(params, records, model.filter_params(params), is_turbo_stream: request.format.turbo_stream?)
        elsif params[:view_type] == "calendar" && action.calendar?
          calendar_filter_by(params, records, applied_filter_params)
        else
          records = records_on_dates(records, calendar_day..calendar_day) if calendar_day
          filter_by(params, records, filter_params: applied_filter_params, keynav: true)
        end
      end

      # Set by a calendar day's "+N more" link, which opens the table with that day's records.
      def calendar_day
        Catalyst::Models::CalendarMonth.day(params[:calendar_day]) if action.calendar?
      end

      def index_template
        view_type = params[:view_type].presence_in(%w[kanban card calendar]) || "table"
        return {partial: "/catalyst/main/#{view_type}"} if turbo_frame_request?

        {render: "/catalyst/main/#{controller.action_name}"}
      end
    end
  end
end
