module CmAdmin
  module ViewHelpers
    module WidgetHelper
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
      def render_table(model_name, table_id, parent_action_name)
        frame_id = table_id
              
        turbo_frame_tag frame_id, src: cm_admin.cm_widget_table_path(model: model_name, id: table_id, frame_id: frame_id, parent_action: parent_action_name) do
          content_tag :div, class: "d-flex justify-content-center p-4" do
            content_tag :div, class: "spinner-border text-primary" do
              content_tag :span, "Loading...", class: "visually-hidden"
            end
          end
        end
      end

      private

      def evaluate_data_source(source, field_name)
        begin
          # Try class method first, then instance method
          if source.class.respond_to?(field_name)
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
