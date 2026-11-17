module CmAdmin
  module Charts
    module Builders
      # Shared by every family of chart: reading the rows, rounding numbers, colouring by name and
      # the default legend. A subclass implements `option` and, when it wants one, `default_legend`.
      class Base
        MUTED_COLOR = "#e9ecef".freeze
        LABEL_LIGHT = "#ffffff".freeze
        LABEL_DARK = "#212529".freeze
        LUMINANCE_WEIGHTS = [0.2126, 0.7152, 0.0722].freeze
        # Positions that put a label on the plot rather than on the series' fill.
        OUTSIDE_LABEL_POSITIONS = %w[top right bottom left outside outsideLeft outsideRight outsideTop outsideBottom].freeze
        # Positions that put a label on the fill itself; everything else keeps the theme colour.
        INSIDE_LABEL_POSITIONS = %w[inside inner center insideLeft insideRight insideTop insideBottom].freeze

        delegate :type, :vertical, :label, :min, :max, :x_label, :y_label, :unit, :decimals, :colors, to: :settings

        def self.raw_rows?
          false
        end

        def initialize(rows, settings)
          @rows = rows
          @settings = settings
        end

        def build
          option.tap do |result|
            legend = default_legend
            result[:legend] = legend if legend && !settings.custom_legend
          end
        end

        private

        attr_reader :rows, :settings

        def default_legend
          nil
        end

        def multi_series?
          rows.first.is_a?(Hash)
        end

        def named_series
          @named_series ||= rows.map { |row| row.symbolize_keys.values_at(:name, :data) }
        end

        def categories
          @categories ||= category_keys.uniq
        end

        def category_keys
          return named_series.flat_map { |_name, data| data.is_a?(Hash) ? data.keys : [] } if multi_series?

          rows.map(&:first)
        end

        # [[series name or nil, values aligned to categories]]
        def series_values
          return [[nil, rows.map { |row| number(row.last) }]] unless multi_series?

          named_series.map do |name, data|
            [name, (data.is_a?(Hash) ? categories.map { |category| data[category] } : data).map { |value| number(value) }]
          end
        end

        # BigDecimal serialises to a JSON string, so every number is sent as an Integer or Float.
        def number(value)
          value = value.to_f if value.is_a?(BigDecimal)
          (decimals && value.is_a?(Numeric)) ? value.round(decimals) : value
        end

        def named_axis(axis, name, gap)
          name.present? ? axis.merge(name:, nameLocation: "middle", nameGap: gap) : axis
        end

        def value_label
          unit.present? ? {formatter: "{c}#{unit}"}.merge(shown_label) : shown_label
        end

        # `label` is a hash of ECharts label options, or false to hide them.
        def shown_label
          case label
          when Hash then label
          when nil then {show: true}
          else {show: label.present?}
          end
        end

        def colored(item, name)
          item.merge(color_style(name))
        end

        def colored_point(value, category)
          color = colors[category.to_s]
          color ? {value:, itemStyle: {color:}} : value
        end

        # The colour a label drawn on top of `fill` is readable in: light on dark fills, ink on
        # light ones, by WCAG relative luminance. nil when the fill can't be read as a colour —
        # a CSS variable, a gradient, a named colour — so the theme's label colour applies.
        def label_color_on(fill)
          rgb = channels_of(fill)
          return unless rgb

          luminance = rgb.each_with_index.sum do |channel, index|
            channel /= 255.0
            LUMINANCE_WEIGHTS[index] * ((channel <= 0.03928) ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4)
          end
          (luminance > 0.18) ? LABEL_DARK : LABEL_LIGHT
        end

        def channels_of(color)
          color = color.to_s.strip
          if (match = color.match(/\A#(\h{2})(\h{2})(\h{2})\z/))
            match.captures.map { |hex| hex.to_i(16) }
          elsif (match = color.match(/\A#(\h{3})\z/))
            match.captures.flat_map(&:chars).map { |hex| (hex * 2).to_i(16) }
          elsif (match = color.match(/\Argb(?:a)?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)/i))
            match.captures.map(&:to_i)
          end
        end

        def outside_label?(label)
          OUTSIDE_LABEL_POSITIONS.include?(label[:position].to_s)
        end

        def inside_label?(label)
          INSIDE_LABEL_POSITIONS.include?(label[:position].to_s)
        end

        def color_style(name, line: false)
          color = colors[name.to_s]
          return {} unless color

          line ? {itemStyle: {color:}, lineStyle: {color:}} : {itemStyle: {color:}}
        end
      end
    end
  end
end
