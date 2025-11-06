module CmAdmin
  module ViewHelpers
    module WidgetHelper
      include Pagy::Backend
      
      def render_chart(ar_object, field_name, chart_type, options)
        content_tag(:div, class: "cm-chart mb-4") do
          data_source = evaluate_data_source(ar_object, field_name)          
          case chart_type
          when :line, :line_chart
            concat(line_chart(data_source, options))
          when :pie, :pie_chart
            concat(pie_chart(data_source, options))
          when :scatter, :scatter_chart
            concat(scatter_chart(data_source, options))
          when :bar, :bar_chart
            concat(bar_chart(data_source, options))
          else
            concat(content_tag(:div, "Unsupported chart type: #{chart_type}", class: "alert alert-warning"))
          end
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

      def evaluate_data_source(source, field_name)
        begin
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
end
