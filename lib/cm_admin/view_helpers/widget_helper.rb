module CmAdmin
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend

      def render_chart(ar_object, field_name, title, description, chart_type, chart_attrs)
        content_tag(:div, class: "cm-chart") do
          scoped_ar_object = apply_permission_scope(ar_object)
          scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
          data_source = ar_object.send(field_name, scoped_ar_object, scoped_filters)
          concat(content_tag(:h5, title, class: "chart-heading"))
          concat(content_tag(:p, description, class: "card-description")) if description.present?
          if data_source.is_a?(String)
            concat(content_tag(:div, data_source, class: "alert alert-warning"))
          elsif data_source.nil? || (data_source.respond_to?(:empty?) && data_source.empty?)
            concat(content_tag(:div, "No data available", class: "alert alert-info"))
          else
            data_source = transform_chart_data(data_source, chart_type)
            chart_attrs = apply_universal_chart_defaults(chart_type, chart_attrs)
            concat(render_chart_by_type(chart_type, data_source, chart_attrs))
          end
        end
      rescue StandardError => e
        content_tag(:div, class: "cm-chart") do
          content_tag(:div, "Error rendering chart: #{e.message}", class: "alert alert-danger")
        end
      end

      def render_metric(ar_object, field_name, title, description)
        scoped_ar_object = apply_permission_scope(ar_object)
        scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
        data_source = ar_object.send(field_name, scoped_ar_object, scoped_filters)
        content_tag(:div, class: "stats-card") do
          concat(content_tag(:h2, data_source.to_s, class: "stats-count"))
          concat(content_tag(:h6, title, class: "stats-heading")) if title.present?
          concat(content_tag(:p, description, class: "card-description")) if description.present?
        end
      end

      def render_table(ar_object, table_widget)
        table_records = fetch_table_records(table_widget, ar_object)
        table_model = table_widget.associated_model_name&.constantize || ar_object.name.constantize
        sorted_records = apply_table_sorting(table_records, table_widget, table_model)
        pagy, paginated_records = paginate_table_records(sorted_records, table_widget)
        render partial: "cm_admin/main/dashboard_table", locals: {
          table: table_widget,
          records: paginated_records,
          table_model:,
          pagy:
        }
      end

      def fetch_table_records(table_widget, ar_object)
        table_model = table_widget.associated_model_name&.constantize || ar_object.name.constantize
        policy_class_name = "CmAdmin::#{table_model.name}PolicyIndexScope"
        policy_scoped_records = policy_class_name.constantize.new(Current.user, table_model).resolve
        method_name = table_widget.source_method
        scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
        scoped_sort = scope_sort_to_table(table_widget)
        ar_object.send(method_name, policy_scoped_records, scoped_filters, scoped_sort)
      end

      def collect_dashboard_widgets(fields)
        widgets = []
        fields&.each do |field|
          if field.is_a?(CmAdmin::Models::Row)
            field.sections&.each { |section| collect_section_widgets(section, widgets) }
            field.widgets&.each { |widget| widgets << widget }
          elsif field.is_a?(CmAdmin::Models::Section)
            collect_section_widgets(field, widgets)
          end
        end
        widgets
      end

      def collect_section_widgets(section, widgets)
        section.widgets&.each { |widget| widgets << widget }
      end

      def widget_name(widget)
        name = case widget
               when CmAdmin::Models::Table then widget.source_method
               when CmAdmin::Models::Alert then widget.header
               else widget.field_name
               end
        name&.to_s&.parameterize&.underscore || 'widget'
      end

      def dashboard_widget_path_base
        "#{CmAdmin::Engine.mount_path}/#{@model.name.tableize}/#{@current_action.name}"
      end

      def dashboard_widget_index(widget)
        collect_dashboard_widgets(@model.available_fields[@current_action.name.to_sym]).index(widget)
      end

      private

      def transform_chart_data(data_source, chart_type)
        return data_source unless data_source.is_a?(Hash) && %i[pie pie_chart].include?(chart_type)

        data_source.map do |name, value|
          {
            name:,
            value:,
            label: { show: value != 0 },
            labelLine: { show: value != 0 },
            emphasis: {
              label: { show: value != 0 }
            }
          }
        end
      end

      def render_chart_by_type(chart_type, data_source, chart_attrs)
        case chart_type
        when :line, :line_chart
          line_chart(data_source, chart_attrs)
        when :pie, :pie_chart
          pie_chart(data_source, chart_attrs)
        when :scatter, :scatter_chart
          scatter_chart(data_source, chart_attrs)
        when :bar, :bar_chart
          bar_chart(data_source, chart_attrs)
        when :stacked_bar, :stacked_bar_chart
          stacked_bar_chart(data_source, chart_attrs)
        else
          content_tag(:div, "Unsupported chart type: #{chart_type}", class: "alert alert-warning")
        end
      end

      def scope_filters_to_dashboard(all_filters, current_action = @current_action)
        return {} unless all_filters.present? && current_action.present?

        permitted_filters = all_filters.respond_to?(:permit!) ? all_filters.permit! : all_filters
        all_filters = permitted_filters.to_h.with_indifferent_access.deep_symbolize_keys
        dashboard_filters = current_action.filters || []
        return {} unless dashboard_filters.present?

        valid_filter_columns = dashboard_filters.map(&:db_column_name).compact.map(&:to_s)
        scoped_filters = %i[multi_select single_select date range].each_with_object({}) do |filter_type, hash|
          next unless all_filters[filter_type].present?

          filter_data = all_filters[filter_type].respond_to?(:permit!) ? all_filters[filter_type].permit! : all_filters[filter_type]
          hash[filter_type] = filter_data.select do |key, _value|
            valid_filter_columns.include?(key.to_s)
          end
        end
        scoped_filters[:search] = all_filters[:search] if all_filters[:search].present?
        scoped_filters
      end

      def scope_sort_to_table(_table_widget)
        sort_column = params[:sort_column]
        sort_direction = params[:sort_direction]
        sort_datatype = params[:sort_datatype]
        return {} unless sort_column.present?

        {
          sort_column:,
          sort_direction:,
          sort_datatype:
        }
      end

      def fetch_records_with_scopes(table_widget, policy_scoped_records)
        table_records = policy_scoped_records
        if table_widget.default_scopes.present?
          table_widget.default_scopes.each do |scope_name|
            if table_records.respond_to?(scope_name)
              table_records = table_records.send(scope_name)
            elsif table_records.klass.respond_to?(scope_name)
              table_records = table_records.merge(table_records.klass.send(scope_name))
            end
          end
        end
        apply_eager_loading(table_records, table_widget)
      end

      def apply_eager_loading(table_records, table_widget)
        if table_records.is_a?(ActiveRecord::Relation) &&
           !table_records.group_values.present? &&
           table_widget.eager_load_associations.present?
          table_records.includes(table_widget.eager_load_associations)
        else
          table_records
        end
      end

      def apply_table_sorting(table_records, table_widget, table_model)
        return table_records if table_records.is_a?(ActiveRecord::Relation) && table_records.group_values.present?

        sort_column = params[:sort_column] || table_widget.default_sort_column
        sort_direction = params[:sort_direction] || table_widget.default_sort_direction || 'desc'

        return table_records unless sort_column.present?

        sort_table_records(table_records, table_model, sort_column, sort_direction)
      end

      def sort_table_records(table_records, table_model, sort_column, sort_direction)
        return table_records unless table_model.column_names.include?(sort_column.to_s)

        table_name = table_model.table_name
        table_records.order("#{table_name}.#{sort_column} #{sort_direction} NULLS LAST")
      end

      def paginate_table_records(table_records, table_widget)
        if table_records.is_a?(Array)
          paginate_array_records(table_records, table_widget)
        elsif table_records.is_a?(ActiveRecord::Relation) && table_records.group_values.present?
          paginate_grouped_records(table_records, table_widget)
        else
          pagy(table_records, items: table_widget.per_page)
        end
      end

      def paginate_array_records(table_records, table_widget)
        page = validate_page_number(table_records.size, table_widget.per_page)
        pagy = Pagy.new(count: table_records.size, page:, items: table_widget.per_page, overflow: :empty_page)
        paginated_records = table_records[pagy.offset, pagy.items] || []
        [pagy, paginated_records]
      end

      def paginate_grouped_records(table_records, table_widget)
        all_records = table_records.to_a
        page = (params[:page] || 1).to_i
        pagy = Pagy.new(count: all_records.size, page:, items: table_widget.per_page)
        paginated_records = all_records[pagy.offset, pagy.items] || []
        [pagy, paginated_records]
      end

      def validate_page_number(total_count, per_page)
        page = (params[:page] || 1).to_i
        total_pages = (total_count.to_f / per_page).ceil
        page = 1 if page > total_pages && total_pages.positive?
        page
      end

      def apply_universal_chart_defaults(chart_type, chart_attrs)
        chart_attrs ||= {}
        vertical = chart_attrs[:options]&.dig(:vertical) || chart_attrs[:vertical]
        legend = chart_attrs[:options]&.dig(:legend)
        label = chart_attrs[:options]&.dig(:label) || chart_attrs[:label]
        default_options = case chart_type
                          when :stacked_bar, :stacked_bar_chart
                            build_chart_defaults(
                              stacked: true,
                              legend: legend || { bottom: '0' },
                              formatter: RailsCharts.js("function (params) { if (params.value != 0) { return params.value; } else { return ''; }}"),
                              vertical:
                            )
                          when :bar, :bar_chart
                            build_chart_defaults(
                              legend: legend || { bottom: '0' },
                              label: label || { show: true },
                              vertical:
                            )
                          when :pie, :pie_chart
                            build_chart_defaults(
                              legend: legend || { orient: 'vertical', right: true },
                              vertical:
                            )
                          else
                            {}
                          end
        default_options.deep_merge(chart_attrs)
      end

      def build_chart_defaults(stacked: false, legend: nil, label: nil, formatter: nil, vertical: false)
        config = { options: { series: { label: { show: true } } } }
        config[:stacked] = true if stacked
        config[:options][:legend] = legend if legend
        config[:options][:series][:label] = label if label
        config[:options][:series][:label][:formatter] = formatter if formatter
        config[:vertical] = vertical
        config
      end

      def apply_permission_scope(ar_object)
        model_class = ar_object.name.constantize
        dashboard_scope_name = get_dashboard_permission_scope(model_class)
        ar_object.send(dashboard_scope_name)
      end

      def get_dashboard_permission_scope(model_class)
        return nil unless defined?(@current_action) && @current_action.present?

        permission = find_permission_by(model_class, @current_action)
        permission&.scope_name
      end
    end
  end
end
