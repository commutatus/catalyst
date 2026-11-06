module CmAdmin
  module Actions
    class Index < Base
      def call
        authorize_with_policy(ar_object)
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
        "CmAdmin::#{model.name}PolicyIndexScope".constantize.new(Current.user, model.name.constantize).resolve
      end

      def filtered_object(records, applied_filter_params)
        if params[:view_type] == "kanban"
          kanban_filter_by(params, records, model.filter_params(params), is_turbo_stream: request.format.turbo_stream?)
        else
          filter_by(params, records, filter_params: applied_filter_params)
        end
      end

      def index_template
        view_type = params[:view_type].presence_in(%w[kanban card]) || "table"
        return {partial: "/cm_admin/main/#{view_type}"} if turbo_frame_request?

        {render: "/cm_admin/main/#{controller.action_name}"}
      end
    end
  end
end
