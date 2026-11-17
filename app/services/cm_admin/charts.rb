module CmAdmin
  # Chart data and options: CmAdmin::Charts::OptionBuilder turns a dashboard method's data into a
  # plain-JSON ECharts option, drawn in the browser by the `chart` Stimulus controller.
  module Charts
    # Returns the "@name" sentinel that references a JavaScript callback registered by the host
    # app's `cm_admin/custom.js` via `registerChartFormatter("name", fn)` (see
    # app/assets/javascripts/cm_admin/modules/chart_formatters.js). Chart options are plain JSON
    # and cannot hold functions, so the chart controller swaps the sentinel for the registered
    # function before the option reaches ECharts — the way RailsCharts.js used to inject
    # callbacks, without eval.
    #
    #   chart :statuses, chart_attrs: {options: {
    #     series: {itemStyle: {color: CmAdmin::Charts.js(:status_colors)}}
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
