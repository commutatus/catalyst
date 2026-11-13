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
              label: (label || {show: true}).merge(formatter: "{b}: {c}#{unit} ({d}%)")
            }]
          }
        end

        private

        def default_legend
          {orient: "vertical", right: true}
        end

        def slices
          return rows.map(&:symbolize_keys) if multi_series?

          rows.map do |name, value|
            visible = {show: value != 0}
            colored({name:, value: number(value), label: visible, labelLine: visible, emphasis: {label: visible}}, name)
          end
        end
      end
    end
  end
end
