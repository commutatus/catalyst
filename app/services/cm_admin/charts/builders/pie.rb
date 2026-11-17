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
          rows.map do |row|
            slice = slice_row(row)
            visible = {show: slice[:value] != 0}
            colored(slice.merge(value: number(slice[:value]), label: visible, labelLine: visible, emphasis: {label: visible}), slice[:name])
          end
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
