module CmAdmin
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend

      def render_chart(ar_object, field_name, title, chart_type, chart_attrs)
        content_tag(:div, class: "cm-chart") do
          data_source = evaluate_data_source(ar_object, field_name)
          concat(content_tag(:h5, title, class: "chart-heading"))
          if data_source.is_a?(String)
            concat(content_tag(:div, data_source, class: "alert alert-warning"))
          elsif data_source.nil? || (data_source.respond_to?(:empty?) && data_source.empty?)
            concat(content_tag(:div, "No data available", class: "alert alert-info"))
          else
            chart_attrs = apply_universal_chart_defaults(chart_type, chart_attrs)
            case chart_type
            when :line, :line_chart
              concat(line_chart(data_source, chart_attrs))
            when :pie, :pie_chart
              concat(pie_chart(data_source, chart_attrs))
            when :scatter, :scatter_chart
              concat(scatter_chart(data_source, chart_attrs))
            when :bar, :bar_chart
              concat(bar_chart(data_source, chart_attrs))
            when :stacked_bar, :stacked_bar_chart
              concat(stacked_bar_chart(data_source, chart_attrs))
            else
              concat(content_tag(:div, "Unsupported chart type: #{chart_type}", class: "alert alert-warning"))
            end
          end
        end
      rescue StandardError => e
        content_tag(:div, class: "cm-chart") do
          content_tag(:div, "Error rendering chart: #{e.message}", class: "alert alert-danger")
        end
      end

      def render_metric(ar_object, field_name, title, description)
        value = evaluate_data_source(ar_object, field_name)
        content_tag(:div, class: "stats-card") do
          concat(content_tag(:h2, value.to_s, class: "stats-count"))
          concat(content_tag(:h6, title, class: "stats-heading")) if title.present?
          concat(content_tag(:p, description, class: "card-description")) if description.present?
        end
      end

      def render_table(_ar_object, table_widget)
        table_model = table_widget.associated_model_name.constantize
        if table_widget.data_source_method.present?
          method_name = table_widget.data_source_method
          scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
          table_records = if table_model.respond_to?(method_name)
                            table_model.send(method_name, filters: scoped_filters)
                          else
                            table_model.all
                          end
        else
          table_records = table_model.all
          if table_widget.default_scopes.present?
            table_widget.default_scopes.each do |scope_name|
              table_records = table_records.send(scope_name) if table_model.respond_to?(scope_name)
            end
          end
          if table_records.is_a?(ActiveRecord::Relation) && !table_records.group_values.present? && table_widget.eager_load.present?
            table_records = table_records.includes(table_widget.eager_load)
          end
        end
        unless table_records.is_a?(ActiveRecord::Relation) && table_records.group_values.present?
          sort_column = params[:sort_column] || table_widget.default_sort_column
          sort_direction = params[:sort_direction] || table_widget.default_sort_direction || 'desc'

          if sort_column.present?
            table_model = table_widget.associated_model_name.constantize
            table_name = table_model.table_name
            if table_model.column_names.include?(sort_column.to_s)
              table_records = table_records.order("#{table_name}.#{sort_column} #{sort_direction} NULLS LAST")
            end
          end
        end
        if table_records.is_a?(Array)
          page = (params[:page] || 1).to_i
          total_pages = (table_records.size.to_f / table_widget.per_page).ceil
          page = 1 if page > total_pages && total_pages.positive?
          pagy = Pagy.new(count: table_records.size, page: page, items: table_widget.per_page, overflow: :empty_page)
          paginated_records = table_records[pagy.offset, pagy.items] || []
        elsif table_records.is_a?(ActiveRecord::Relation) && table_records.group_values.present?
          all_records = table_records.to_a
          page = (params[:page] || 1).to_i
          pagy = Pagy.new(count: all_records.size, page: page, items: table_widget.per_page)
          paginated_records = all_records[pagy.offset, pagy.items] || []
        else
          pagy, paginated_records = pagy(table_records, items: table_widget.per_page)
        end
        render partial: "cm_admin/main/dashboard_table", locals: {
          table: table_widget,
          records: paginated_records,
          pagy: pagy
        }
      end

      private

      def scope_filters_to_dashboard(all_filters)
        return {} if all_filters.blank? || !defined?(@current_action) || @current_action.nil?

        dashboard_filters = @current_action.filters || []
        return {} if dashboard_filters.empty?

        valid_filter_columns = dashboard_filters.map(&:db_column_name).compact.map(&:to_s)
        scoped_filters = {}

        if all_filters[:multi_select].present? || all_filters['multi_select'].present?
          multi_select = all_filters[:multi_select] || all_filters['multi_select']
          scoped_multi = multi_select.select { |key, _value| valid_filter_columns.include?(key.to_s) }
          scoped_filters[:multi_select] = scoped_multi if scoped_multi.present?
        end

        if all_filters[:single_select].present? || all_filters['single_select'].present?
          single_select = all_filters[:single_select] || all_filters['single_select']
          scoped_single = single_select.select { |key, _value| valid_filter_columns.include?(key.to_s) }
          scoped_filters[:single_select] = scoped_single if scoped_single.present?
        end

        if all_filters[:date].present? || all_filters['date'].present?
          date_filters = all_filters[:date] || all_filters['date']
          scoped_date = date_filters.select { |key, _value| valid_filter_columns.include?(key.to_s) }
          scoped_filters[:date] = scoped_date if scoped_date.present?
        end

        if all_filters[:range].present? || all_filters['range'].present?
          range_filters = all_filters[:range] || all_filters['range']
          scoped_range = range_filters.select { |key, _value| valid_filter_columns.include?(key.to_s) }
          scoped_filters[:range] = scoped_range if scoped_range.present?
        end

        scoped_filters[:search] = all_filters[:search] || all_filters['search'] if all_filters[:search].present? || all_filters['search'].present?
        scoped_filters
      end

      def apply_universal_chart_defaults(chart_type, chart_attrs)
        chart_attrs ||= {}

        case chart_type
        when :stacked_bar, :stacked_bar_chart
          default_options = {
            stacked: true,
            options: {
              legend: { bottom: '0' },
              series: {
                label: {
                  show: true,
                  formatter: RailsCharts.js("function (params) { if (params.value != 0) { return params.value; } else { return ''; }}")
                }
              }
            }
          }
          chart_attrs = default_options.deep_merge(chart_attrs)
        when :bar, :bar_chart
          default_options = {
            options: {
              series: {
                label: {
                  show: true,
                  position: 'top'
                }
              }
            }
          }
          chart_attrs = default_options.deep_merge(chart_attrs)
        when :pie, :pie_chart
          default_options = {
            options: {
              legend: { orient: 'vertical', right: true },
              series: {
                label: {
                  show: true,
                  formatter: RailsCharts.js("function (params) { return params.name + ': ' + params.value + ' (' + params.percent + '%)'; }")
                }
              }
            }
          }
          chart_attrs = default_options.deep_merge(chart_attrs)
        end

        chart_attrs
      end

      def evaluate_data_source(source, field_name)
        if source.is_a?(ActiveRecord::Relation)
          model_class = source.klass
          if model_class.respond_to?(field_name)
            model_class.send(field_name, source)
          else
            "Method #{field_name} not found on #{model_class}"
          end
        elsif source.class.respond_to?(field_name)
          source.class.send(field_name)
        elsif source.respond_to?(field_name)
          source.send(field_name)
        else
          "Method #{field_name} not found on #{source.class}"
        end
      rescue StandardError => e
        Rails.logger.error "Error evaluating dashboard data source: #{e.message}"
        "Error: #{e.message}"
      end
    end
  end
end
