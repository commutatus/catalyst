module CmAdmin
  module ViewHelpers
    module WidgetHelper
      def render_chart(ar_object, field_name, chart_type, options)
        content_tag(:div, class: "cm-chart mb-4") do
          data_source = evaluate_data_source(ar_object, field_name)
          
          # Set vintage as default theme if no theme is specified
          chart_options = { theme: 'roma' }.merge(options || {})
          
          case chart_type
          when :line, :line_chart
            concat(line_chart(data_source, chart_options))
          when :pie, :pie_chart
            concat(pie_chart(data_source, chart_options))
          when :scatter, :scatter_chart
            concat(scatter_chart(data_source, chart_options))
          when :bar, :bar_chart
            concat(bar_chart(data_source, chart_options))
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

      def render_summary(ar_object, field_name, title, description)
        data = evaluate_data_source(ar_object, field_name)
        content_tag(:div, class: "cm-summary mb-4") do
          if data.is_a?(ActiveRecord::Base) || data.is_a?(Class) && data < ActiveRecord::Base
            render_model_summary(data)
          elsif data.is_a?(Array) || data.is_a?(ActiveRecord::Relation)
            render_collection_summary(data)
          else
            content_tag(:div, data.to_s, class: "summary-content")
          end
        end
      end

      # Additional helper methods to complete the implementation
      def render_model_summary(model)
        # Implementation for model summary rendering
        content_tag(:div, "Model: #{model.name}", class: "summary-model")
      end

      def render_collection_summary(collection)
        # Implementation for collection summary rendering
        content_tag(:div, "Collection with #{collection.size} items", class: "summary-collection")
      end

      def render_change_over_period(component)
        # Implementation for change over period rendering
        content_tag(:div, "Change over period component", class: "change-over-period")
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
