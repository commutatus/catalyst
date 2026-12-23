module Catalyst
  module Actions
    module Helpers
      module PageView
        def set_current_ct_page_view
          assign_instance_variable(:@current_ct_page_view, Catalyst::PageView.find_by(id: params[:current_ct_page_view_id], owner: ::Current.user))

          assign_instance_variable(:@records_per_page, requested_per_page || current_ct_page_view&.records_per_page || Catalyst.default_per_page)
          Pagy::VARS[:items] = controller.instance_variable_get(:@records_per_page)

          available_fields = model.available_fields[ctrl_action&.name] || []
          assign_instance_variable(:@available_fields, available_fields)

          visible_columns = current_ct_page_view&.visible_columns
          hidden_columns = current_ct_page_view&.hidden_columns

          if (visible_columns.blank? && hidden_columns.blank?) || ctrl_action.blank?
            selected_columns, hidden_column_fields = partition_by_viewability(available_fields)
            assign_instance_variable(:@selected_columns, selected_columns)
            assign_instance_variable(:@hidden_columns, hidden_column_fields)
            return
          end

          available_field_names = available_fields.map { |field| field.field_name.to_s }

          visible_columns &= available_field_names
          hidden_columns &= available_field_names

          new_fields = available_field_names - (visible_columns + hidden_columns)

          selected_columns = visible_columns.map do |column_name|
            available_fields.select { |field| field.field_name.to_s == column_name }
          end.flatten
          selected_columns += available_fields.select { |field| new_fields.include?(field.field_name.to_s) && field.viewable }
          assign_instance_variable(:@selected_columns, selected_columns)

          hidden_column_fields = hidden_columns.map do |column_name|
            available_fields.select { |field| field.field_name.to_s == column_name }
          end.flatten
          hidden_column_fields += available_fields.select { |field| new_fields.include?(field.field_name.to_s) && !field.viewable }
          assign_instance_variable(:@hidden_columns, hidden_column_fields)
        end

        def default_ct_page_view_url
          return unless apply_default_ct_page_view?

          page_views_for(model.name, associated_model&.name || "")
            .find_by(is_default: true)
            &.apply_url(request.url)
        end

        def page_views_for(ar_model_name, associated_ar_model_name)
          Catalyst::PageView.where(
            owner: ::Current.user,
            ar_model_name: ar_model_name,
            associated_ar_model_name: associated_ar_model_name
          ).order(updated_at: :desc)
        end

        private

        def partition_by_viewability(fields)
          fields.partition { |field| !field.is_a?(Catalyst::Models::Column) || field.viewable }
        end

        def owned_page_view = ::Catalyst::PageView.find_by!(id: params[:id], owner: ::Current.user)

        def render_page_view_list(saved_views)
          list = {partial: "catalyst/page_view/ct_page_view_list", locals: {saved_views:, current_ct_page_view:}}
          respond(
            turbo_stream: {stream: {action: :replace, target: "ct_page_views_content", **list}},
            html: list
          )
        end

        def render_page_view_list_for(ct_page_view)
          render_page_view_list(page_views_for(ct_page_view.ar_model_name, ct_page_view.associated_ar_model_name))
        end

        def ct_page_view_params
          permitted = params.require(:ct_page_view).permit(
            :name, :ar_model_name, :associated_ar_model_name, :filter_params, :sort_params,
            :visible_columns, :hidden_columns, :records_per_page, :view_type
          )

          visible_columns = parse_json_param(permitted[:visible_columns], default: [])
          hidden_columns = parse_json_param(permitted[:hidden_columns], default: [])

          {
            name: permitted[:name],
            ar_model_name: permitted[:ar_model_name],
            associated_ar_model_name: permitted[:associated_ar_model_name],
            owner: ::Current.user,
            filter_params: parse_json_param(permitted[:filter_params]),
            sort_params: parse_json_param(permitted[:sort_params]),
            visible_columns: visible_columns,
            hidden_columns: hidden_columns - visible_columns,
            records_per_page: permitted[:records_per_page].to_i.positive? ? permitted[:records_per_page].to_i : Catalyst.default_per_page,
            view_type: permitted[:view_type].to_s.delete_suffix("_view").presence_in(Catalyst::PageView.view_types.keys) || "table"
          }
        end

        def parse_json_param(value, default: {})
          return default if value.blank?

          parsed = JSON.parse(value)
          parsed.is_a?(default.class) ? parsed : default
        rescue JSON::ParserError
          default
        end

        def apply_default_ct_page_view?
          request.get? && request.format.html? && !request.xhr? && !controller.send(:turbo_frame_request?) &&
            params[:current_ct_page_view_id].blank? &&
            params[Catalyst::PageView::CLEARED_PARAM].blank? &&
            params[:filters].blank? &&
            params[:clear_filters].blank?
        end

        def requested_per_page
          per_page = params[:per_page].to_i
          per_page if per_page_options.include?(per_page)
        end

        def per_page_options
          defined?(::PER_PAGE_OPTIONS) ? ::PER_PAGE_OPTIONS : [10, 20, 50, 100]
        end
      end
    end
  end
end
