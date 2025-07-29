module CmAdmin
  module ViewHelpers
    module DashboardDisplayHelper
      # Helper methods for rendering dashboards and their components

      def show_dashboard(dashboard, _options = {})
        return unless dashboard

        content_tag(:div, class: "cm-dashboard", id: "dashboard-#{dashboard.name.to_s.parameterize}") do
          concat(content_tag(:h2, dashboard.name, class: "dashboard-title"))
          dashboard.widgets.each_value do |widget|
            concat(render_widget(widget))
          end
        end
      end

      def render_widget(widget)
        content_tag(:div, class: "cm-widget", id: "widget-#{widget.name.to_s.parameterize}") do
          if widget.sections.any?
            widget.sections.each do |section|
              concat(render_section(section))
            end
          else
            # If no sections, render components directly in the widget
            widget.components.each do |component|
              concat(render_component(component))
            end
          end
        end
      end

      def render_section(section)
        content_tag(:div, class: "cm-section card shadow-sm mb-4") do
          concat(content_tag(:div, class: "card-header") do
            content_tag(:h4, section[:title], class: "card-title mb-0")
          end)

          concat(content_tag(:div, class: "card-body") do
            section[:components].each do |component|
              concat(render_component(component))
            end
          end)
        end
      end

      def render_component(component)
        case component[:type]
        when :chart
          render_chart(component)
        when :metric
          render_metric(component)
        when :summary
          render_summary(component)
        when :change_over_period
          render_change_over_period(component)
        when :table
          render_table(component)
        else
          content_tag(:div, "Unsupported component type: #{component[:type]}", class: "alert alert-warning")
        end
      end

      def render_chart(component)
        content_tag(:div, class: "cm-chart mb-4") do
          concat(content_tag(:h5, component[:title], class: "chart-title")) if component[:title].present?

          data = evaluate_data_source(component[:data], ar_object: @ar_object)
          chart_options = component[:options] || {}

          case component[:chart_type]
          when :line, :line_chart
            concat(line_chart(data, chart_options))
          when :pie, :pie_chart
            concat(pie_chart(data, chart_options))
          when :column, :column_chart
            concat(column_chart(data, chart_options))
          when :bar, :bar_chart
            concat(bar_chart(data, chart_options))
          when :area, :area_chart
            concat(area_chart(data, chart_options))
          when :scatter, :scatter_chart
            concat(scatter_chart(data, chart_options))
          else
            concat(content_tag(:div, "Unsupported chart type: #{component[:chart_type]}", class: "alert alert-warning"))
          end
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

      def render_table(component)
        # Implementation for table rendering
        content_tag(:div, "Table component", class: "table-component")
      end

      private

      def evaluate_data_source(source, ar_object: nil)
        return source unless source.is_a?(Proc)

        begin
          source.call(ar_object)
        rescue ArgumentError
          source.call
        rescue StandardError => e
          Rails.logger.error "Error evaluating dashboard data source: #{e.message}"
          "Error: #{e.message}"
        end
      end
    end
  end
end
