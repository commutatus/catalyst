module CmAdmin
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend

      def render_chart(ar_object, field_name, title, chart_type, chart_attrs)
        content_tag(:div, class: "cm-chart") do
          scoped_ar_object = apply_permission_scope(ar_object)
          if dashboard_helper_available?(field_name)
            scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
            data_source = send(field_name.to_sym, scoped_ar_object, scoped_filters)
          else
            data_source = evaluate_data_source(scoped_ar_object, field_name)
          end
          concat(content_tag(:h5, title, class: "chart-heading"))
          if data_source.is_a?(String)
            concat(content_tag(:div, data_source, class: "alert alert-warning"))
          elsif data_source.nil? || (data_source.respond_to?(:empty?) && data_source.empty?)
            concat(content_tag(:div, "No data available", class: "alert alert-info"))
          else
            data_source = transform_chart_data(data_source)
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
        if dashboard_helper_available?(field_name)
          scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
          value = send(field_name.to_sym, scoped_ar_object, scoped_filters)
        else
          value = evaluate_data_source(scoped_ar_object, field_name)
        end
        content_tag(:div, class: "stats-card") do
          concat(content_tag(:h2, value.to_s, class: "stats-count"))
          concat(content_tag(:h6, title, class: "stats-heading")) if title.present?
          concat(content_tag(:p, description, class: "card-description")) if description.present?
        end
      end

      def render_table(ar_object, table_widget)
        table_model = if table_widget.associated_model_name.present?
                        table_widget.associated_model_name.constantize
                      else
                        ar_object.name.constantize
                      end
        table_records = fetch_table_records(table_widget, table_model)
        table_records = apply_table_sorting(table_records, table_widget, table_model)
        pagy, paginated_records = paginate_table_records(table_records, table_widget)
        render partial: "cm_admin/main/dashboard_table", locals: {
          table: table_widget,
          table_model: table_model,
          records: paginated_records,
          pagy: pagy
        }
      end

      private

      def transform_chart_data(data_source)
        return data_source unless data_source.is_a?(Hash)

        data_source.map do |name, value|
          {
            name: name,
            value: value,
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

      def fetch_table_records(table_widget, table_model)
        policy_scoped_records = apply_policy_scope(table_model)
        if table_widget.data_source_method.present?
          fetch_records_from_method(table_widget, policy_scoped_records)
        else
          fetch_records_with_scopes(table_widget, policy_scoped_records)
        end
      end

      def apply_policy_scope(table_model)
        policy_class_name = "CmAdmin::#{table_model.name}PolicyIndexScope"
        if Object.const_defined?(policy_class_name)
          policy_class_name.constantize.new(Current.user, table_model).resolve
        else
          Rails.logger.warn "No policy scope found for #{table_model.name}, using unscoped model"
          table_model
        end
      rescue NameError => e
        Rails.logger.warn "Policy scope error for #{table_model.name}: #{e.message}, using unscoped model"
        table_model
      end

      def fetch_records_from_method(table_widget, scoped_records)
        method_name = table_widget.data_source_method
        scoped_filters = scope_filters_to_dashboard(params[:filters] || {})
        if scoped_records.respond_to?(method_name)
          scoped_records.send(method_name, filters: scoped_filters)
        elsif scoped_records.klass.respond_to?(method_name)
          scoped_records.klass.send(method_name, scoped_records, filters: scoped_filters)
        else
          scoped_records.none
        end
      end

      def scope_filters_to_dashboard(all_filters)
        return {} if all_filters.blank? || !defined?(@current_action) || @current_action.nil?

        dashboard_filters = @current_action.filters || []
        return {} if dashboard_filters.empty?

        valid_filter_columns = dashboard_filters.map(&:db_column_name).compact.map(&:to_s)
        scoped_filters = {}
        %i[multi_select single_select date range].each do |filter_type|
          next unless all_filters[filter_type].present?

          scoped = all_filters[filter_type].select { |key, _value| valid_filter_columns.include?(key.to_s) }
          scoped_filters[filter_type] = scoped if scoped.present?
        end
        scoped_filters[:search] = all_filters[:search] if all_filters[:search].present?
        scoped_filters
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
        default_options = case chart_type
                          when :stacked_bar, :stacked_bar_chart
                            build_chart_defaults(
                              stacked: true,
                              legend: { bottom: '0' },
                              formatter: RailsCharts.js("function (params) { if (params.value != 0) { return params.value; } else { return ''; }}")
                            )
                          when :bar, :bar_chart
                            build_chart_defaults(
                              label_position: 'top'
                            )
                          when :pie, :pie_chart
                            build_chart_defaults(
                              legend: { orient: 'vertical', right: true }
                            )
                          else
                            {}
                          end
        default_options.deep_merge(chart_attrs)
      end

      def build_chart_defaults(stacked: false, legend: nil, label_position: nil, formatter: nil)
        config = { options: { series: { label: { show: true } } } }
        config[:stacked] = true if stacked
        config[:options][:legend] = legend if legend
        config[:options][:series][:label][:position] = label_position if label_position
        config[:options][:series][:label][:formatter] = formatter if formatter
        config
      end

      def evaluate_data_source(source, field_name)
        if source.is_a?(ActiveRecord::Relation)
          model_class = source.klass
          if model_class.respond_to?(field_name)
            model_class.send(field_name, source)
          elsif respond_to?(field_name)
            send(field_name, source)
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

      def dashboard_helper_available?(helper_method)
        return false if helper_method.blank?

        if defined?(CmAdmin::ViewHelpers::DashboardHelper) && 
           CmAdmin::ViewHelpers::DashboardHelper.method_defined?(helper_method.to_sym)
          return true
        end        
        respond_to?(helper_method.to_sym)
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
