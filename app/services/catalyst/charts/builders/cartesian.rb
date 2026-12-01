module Catalyst
  module Charts
    module Builders
      class Cartesian < Base
        SERIES_TYPES = {
          line: "line", area: "line", stacked_area: "line",
          bar: "bar", horizontal_bar: "bar", stacked_bar: "bar", stacked_horizontal_bar: "bar"
        }.freeze
        HORIZONTAL = %i[horizontal_bar stacked_horizontal_bar].freeze
        STACKED = %i[stacked_area stacked_bar stacked_horizontal_bar].freeze
        AREAS = %i[area stacked_area].freeze

        def option
          {
            tooltip: bar? ? {trigger: "axis", axisPointer: {type: "shadow"}} : {trigger: "axis"},
            toolbox: {feature: {saveAsImage: {}}},
            xAxis: named_axis(horizontal? ? value_axis : category_axis, x_label, 30),
            yAxis: named_axis(horizontal? ? category_axis : value_axis, y_label, 45),
            series: series_values.each_with_index.map { |(name, values), index| series_for(name, values, index) }
          }
        end

        private

        def default_legend
          return {show: false} if highlighting?

          {bottom: "0"} if bar? || stacked?
        end

        def category_axis
          {type: "category", data: categories}
        end

        def value_axis
          axis = {type: "value"}
          axis[:axisLabel] = {formatter: "{value}#{unit}"} if unit.present?
          axis
        end

        def series_for(name, values, index)
          fill = fill_for(name, index)
          series = {type: SERIES_TYPES.fetch(type), data: points(values, fill)}
          series[:name] = name if name
          series[:label] = bar_label(fill) if bar?
          series.merge!(color_style(name, line: !bar?))
          series[:areaStyle] = area_style(fill) if area?
          series[:stack] = "stack" if stacked?
          # Segments of a stack touch, so they are squared off whatever the theme's bar radius.
          series[:itemStyle] = (series[:itemStyle] || {}).merge(borderRadius: 0) if bar? && stacked?
          series
        end

        def points(values, fill = nil)
          points = data_points(values)
          points = label_points(points, fill) if bar?
          return points unless bar? && stacked?

          # Hide "0" labels on empty stack segments; the tooltip still shows the value.
          points.map do |point|
            value = point.is_a?(Hash) ? point[:value] : point
            next point unless value.nil? || value.zero?

            point.is_a?(Hash) ? point.merge(label: {show: false}) : {value: point, label: {show: false}}
          end
        end

        def data_points(values)
          return highlighted_points(values) if highlighting?
          return values if multi_series?

          colored_points(values)
        end

        def colored_points(values)
          values.zip(categories).map { |value, category| colored_point(value, category) }
        end

        def highlighting?
          settings.highlight.present? && bar? && !multi_series?
        end

        def highlighted_points(values)
          target = highlighted_category(values)
          return colored_points(values) unless categories.include?(target)

          values.zip(categories).map do |value, category|
            if category == target
              color_style(category).merge(value:, label: {show: true, position: horizontal? ? "right" : "top", fontWeight: 600})
            else
              {value:, itemStyle: {color: MUTED_COLOR}, label: {show: false}}
            end
          end
        end

        def highlighted_category(values)
          return settings.highlight unless %i[max min].include?(settings.highlight)

          categories.zip(values).reject { |_category, value| value.nil? }.public_send(:"#{settings.highlight}_by", &:last)&.first
        end

        def bar_label(fill)
          return value_label if outside_label?(shown_label) || shown_label[:show] == false

          contrasting(value_label, fill)
        end

        def label_points(points, fill)
          return points if shown_label[:show] == false || outside_label?(shown_label)

          series_color = label_color_on(fill) || LABEL_DARK
          points.map do |point|
            point_fill = point.is_a?(Hash) ? (point.dig(:itemStyle, :color) || fill) : fill
            value = point.is_a?(Hash) ? point[:value] : point
            outside = (value == 0) || (point.is_a?(Hash) && outside_label?(point[:label] || {}))
            color = outside ? LABEL_DARK : label_color_on(point_fill)
            if color.nil? || color == series_color || (point.is_a?(Hash) && point.dig(:label, :show) == false)
              point
            elsif point.is_a?(Hash)
              point.merge(label: (point[:label] || {}).merge(color:))
            else
              {value: point, label: {color:}}
            end
          end
        end

        def area_style(fill)
          rgb = channels_of(fill)
          return {} unless rgb

          fade = ->(alpha) { "rgba(#{rgb.join(", ")}, #{alpha})" }
          {color: {type: "linear", x: 0, y: 0, x2: 0, y2: 1, colorStops: [{offset: 0, color: fade.call(0.35)}, {offset: 1, color: fade.call(0)}]}}
        end

        def horizontal?
          vertical.present? || HORIZONTAL.include?(type)
        end

        def bar?
          SERIES_TYPES.fetch(type) == "bar"
        end

        def area?
          AREAS.include?(type)
        end

        def stacked?
          STACKED.include?(type)
        end
      end
    end
  end
end
