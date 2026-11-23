module Catalyst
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
              label: shown_label.reverse_merge(formatter: label_formatter)
            }]
          }
        end

        private

        def default_legend
          {orient: "vertical", right: true}
        end

        def label_formatter
          inside_label?(shown_label) ? "{c}#{unit}" : "{b}: {c}#{unit} ({d}%)"
        end

        def slices
          rows.each_with_index.map do |row, index|
            slice = slice_row(row)
            visible = {show: slice[:value] != 0}
            colored(slice.merge(value: number(slice[:value]), label: slice_label(visible, index, slice), labelLine: visible, emphasis: {label: visible}), slice[:name])
          end
        end

        def slice_label(visible, index, slice)
          return visible unless inside_label?(shown_label)

          contrasting(visible, fill_for(slice[:name], index))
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
