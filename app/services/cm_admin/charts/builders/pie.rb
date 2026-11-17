module CmAdmin
  module Charts
    module Builders
      class Pie < Base
        def option
          {
            tooltip: {trigger: "item"},
            series: [{
              type: "pie",
              radius: (type == :donut) ? %w[40% 70%] : "70%",
              data: slices,
              label: shown_label.merge(formatter: "{b}: {c}#{unit} ({d}%)")
            }]
          }
        end

        private

        def default_legend
          {orient: "vertical", right: true}
        end

        def slices
          rows.each_with_index.map do |row, index|
            slice = slice_row(row)
            visible = {show: slice[:value] != 0}
            colored(slice.merge(value: number(slice[:value]), label: slice_label(visible, index, slice), labelLine: visible, emphasis: {label: visible}), slice[:name])
          end
        end

        # A label drawn inside a slice takes a colour that contrasts the slice's fill — the
        # `colors` entry or the palette colour at the slice's index. Outside labels land on the
        # plot and keep the theme's colour.
        def slice_label(visible, index, slice)
          return visible unless inside_label?(shown_label)

          palette = settings.palette
          fill = colors[slice[:name].to_s] || (palette[index % palette.size] if palette.any?)
          color = label_color_on(fill)
          (color && color != LABEL_DARK) ? visible.merge(color:) : visible
        end

        def slice_row(row)
          return {name: row[0], value: row[1]} unless row.is_a?(Hash)

          row = row.symbolize_keys
          if row[:data].is_a?(Hash)
            raise ArgumentError, "Pie charts take one value per slice; #{row[:name].inspect} is a series of them, which belongs on a bar or line chart"
          end

          row
        end
      end
    end
  end
end
