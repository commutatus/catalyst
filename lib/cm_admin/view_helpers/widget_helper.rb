module CmAdmin
  module ViewHelpers
    module WidgetHelper
      def render_chart(ar_object, field_name, chart_type, options)
        content_tag(:div, class: "cm-chart mb-4") do
          data_source = evaluate_data_source(ar_object, field_name).to_json        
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

      def line_chart(data_source, options = {})
        content_tag(:div, class: "cm-line-chart mb-4", data: { controller: "cmchart", 
        "cmchart-data-value" => data_source,
        "cmchart-type-value" => "line",
        "cmchart-options-value" => options }) do
          concat(content_tag(:canvas, "", data: { cmchart_target: "canvas" }))
        end
      end

      def pie_chart(data_source, options = {})
        content_tag(:div, class: "cm-pie-chart mb-4", data: { controller: "cmchart", 
        "data-cmchart-data-value" => data_source,
        "data-cmchart-type-value" => "pie",
        "data-cmchart-options-value" => options }) do
          concat(content_tag(:canvas, "", data: { cmchart_target: "canvas" }))
        end
      end

      def scatter_chart(data_source, options = {})
        options = {
          responsive: true,
          plugins: {
            legend: {
              position: 'top',
            },
            title: {
              display: true,
              text: 'Chart.js Scatter Chart'
            }
          }
        }
        content_tag(:div, class: "cm-scatter-chart mb-4", data: { controller: "cmchart", 
        "data-cmchart-data-value" => data_source,
        "data-cmchart-type-value" => "scatter",
        "data-cmchart-options-value" => options }) do
          concat(content_tag(:canvas, "", data: { cmchart_target: "canvas" }))
        end
      end

      def bar_chart(data_source, options = {})
        content_tag(:div, class: "cm-bar-chart mb-4", data: { controller: "cmchart", 
        "data-cmchart-data-value" => data_source,
        "data-cmchart-type-value" => "bar",
        "data-cmchart-options-value" => options }) do
          concat(content_tag(:canvas, "", data: { cmchart_target: "canvas" }))
        end
      end

      def render_metric(component)
        value = evaluate_data_source(component[:value], ar_object: @ar_object)
        label = component[:title].presence || ""

        content_tag(:div, class: "cm-metric mb-4") do
          concat(content_tag(:div, class: "metric-value display-4 fw-bold") do
            concat(value.to_s)
          end)

          concat(content_tag(:div, label, class: "metric-label text-muted")) if label.present?

          concat(content_tag(:div, component[:description], class: "metric-description small text-muted mt-2")) if component[:description].present?
        end
      end

      def render_summary(component)
        options = component[:options] || {}
        data = evaluate_data_source(options[:data])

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
