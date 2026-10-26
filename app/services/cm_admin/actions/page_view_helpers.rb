module CmAdmin
  module Actions
    module PageViewHelpers
      def set_current_ct_page_view
        assign_ivar(:@current_ct_page_view, CtPageView.find_by(id: params[:current_ct_page_view_id], owner: Current.user))

        assign_ivar(:@records_per_page, requested_per_page || current_ct_page_view&.records_per_page || ::DEFAULT_PER_PAGE)
        Pagy::VARS[:items] = controller.instance_variable_get(:@records_per_page)

        available_fields = model.available_fields[ctrl_action&.name] || []
        assign_ivar(:@available_fields, available_fields)

        visible_columns = current_ct_page_view&.visible_columns
        hidden_columns = current_ct_page_view&.hidden_columns

        if (visible_columns.blank? && hidden_columns.blank?) || ctrl_action.blank?
          assign_ivar(:@selected_columns, available_fields)
          assign_ivar(:@hidden_columns, [])
          return
        end

        available_field_names = available_fields.map { |field| field.field_name.to_s }

        visible_columns &= available_field_names
        hidden_columns &= available_field_names

        new_fields = available_field_names - (visible_columns + hidden_columns)

        selected_columns = visible_columns.map do |column_name|
          available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten
        selected_columns += available_fields.select { |field| new_fields.include?(field.field_name.to_s) }
        assign_ivar(:@selected_columns, selected_columns)

        assign_ivar(:@hidden_columns, hidden_columns.map do |column_name|
          available_fields.select { |field| field.field_name.to_s == column_name }
        end.flatten)
      end

      def default_ct_page_view_url
        return unless apply_default_ct_page_view?

        page_views_for(model.name, associated_model&.name || "")
          .find_by(is_default: true)
          &.apply_url(request.url)
      end

      def apply_default_ct_page_view?
        request.get? && request.format.html? && !request.xhr? && !controller.send(:turbo_frame_request?) &&
          params[:current_ct_page_view_id].blank? &&
          params[CtPageView::CLEARED_PARAM].blank? &&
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

      def page_views_for(ar_model_name, associated_ar_model_name)
        CtPageView.where(
          owner: Current.user,
          ar_model_name: ar_model_name,
          associated_ar_model_name: associated_ar_model_name
        ).order(updated_at: :desc)
      end
    end
  end
end
