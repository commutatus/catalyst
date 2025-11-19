module CmAdmin
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend

      def render_chart(ar_object, field_name, chart_type, chart_attrs)
        content_tag(:div, class: "cm-chart mb-4") do
          data_source = evaluate_data_source(ar_object, field_name)
          
          # Handle error strings or invalid data
          if data_source.is_a?(String)
            concat(content_tag(:div, data_source, class: "alert alert-warning"))
          elsif data_source.nil? || (data_source.respond_to?(:empty?) && data_source.empty?)
            concat(content_tag(:div, "No data available", class: "alert alert-info"))
          else
            # Apply universal chart defaults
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
        content_tag(:div, class: "cm-chart mb-4") do
          content_tag(:div, "Error rendering chart: #{e.message}", class: "alert alert-danger")
        end
      end

      def render_metric(ar_object, field_name, title, description)
        value = evaluate_data_source(ar_object, field_name)
        content_tag(:div, class: "card h-100") do
          content_tag(:div, class: "card-body text-center") do
            concat(content_tag(:div, value.to_s, class: "metric-value display-4 fw-bold text-secondary"))
            concat(content_tag(:div, title, class: "metric-label text-muted")) if title.present?
            concat(content_tag(:div, description, class: "metric-description small text-muted mt-2")) if description.present?
          end
        end
      end

      def render_table(ar_object, table_widget)
        # Get the filtered records from dashboard
        if ar_object.is_a?(ActiveRecord::Relation)
          table_records = ar_object
        else
          # Fallback to all records if not filtered
          table_model = table_widget.associated_model_name.constantize
          table_records = table_model.all
        end

        # Apply eager loading if specified
        table_records = table_records.includes(table_widget.eager_load) if table_widget.eager_load.present?
        
        # Apply sorting if params present
        if params[:sort_column].present?
          sort_column = params[:sort_column]
          sort_direction = params[:sort_direction] || 'asc'
          table_records = table_records.order("#{sort_column} #{sort_direction}")
        end

        # Paginate
        pagy, paginated_records = pagy(table_records, items: table_widget.per_page)
        
        # Render the table partial directly
        render partial: "cm_admin/main/dashboard_table", locals: {
          table: table_widget,
          records: paginated_records,
          pagy: pagy
        }
      end

      private

      # Apply universal chart defaults for all charts
      def apply_universal_chart_defaults(chart_type, chart_attrs)
        chart_attrs ||= {}
        
        case chart_type
        when :stacked_bar, :stacked_bar_chart
          # Universal defaults for stacked bar charts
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
          # Deep merge user options with defaults (user options take precedence)
          chart_attrs = default_options.deep_merge(chart_attrs)
        when :bar, :bar_chart
          # Universal defaults for bar charts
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
          # Universal defaults for pie charts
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
        # Check if source is an ActiveRecord Relation (filtered records from dashboard)
        if source.is_a?(ActiveRecord::Relation)
          model_class = source.klass
          # Pass the filtered scope to the class method
          if model_class.respond_to?(field_name)
            model_class.send(field_name, source)
          else
            "Method #{field_name} not found on #{model_class}"
          end
        # Try class method first, then instance method (for non-dashboard contexts)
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
