module Catalyst
  module Charts
    # References a callback registered in JS with registerChartFormatter("name", fn).
    #
    #   chart :statuses, chart_attrs: {options: {
    #     series: {itemStyle: {color: Catalyst::Charts.js(:status_colors)}}
    #   }}
    def self.js(name)
      name = name.to_s
      unless name.match?(/\A[a-zA-Z_$][a-zA-Z0-9_$]*\z/)
        raise ArgumentError, "formatter name must be a JavaScript identifier, got #{name.inspect}"
      end

      "@#{name}"
    end
  end
end
