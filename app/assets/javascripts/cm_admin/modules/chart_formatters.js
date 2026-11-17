// Named JavaScript callbacks for chart options. Chart options travel to the browser as JSON,
// which cannot carry functions, so a host app registers its callbacks here and an option
// references one by name — `formatter: "@statusColors"`, written `CmAdmin::Charts.js(:status_colors)`
// in the DSL. The chart controller swaps each "@name" sentinel for the registered function
// before handing the option to ECharts.
//
// Register in the host app's `cm_admin/custom.js` (imported before the controllers):
//
//   import { registerChartFormatter } from "cm_admin/modules/chart_formatters";
//   registerChartFormatter("statusColors", (params) => colors[params.name] || "#5470c6");
const chartFormatters = {};

export function registerChartFormatter(name, formatter) {
  chartFormatters[name] = formatter;
}

export function chartFormatter(name) {
  return chartFormatters[name];
}

// Host scripts that are not ES modules (an inline script in a layout) reach the same registry.
window.CmAdmin = Object.assign(window.CmAdmin || {}, {
  registerChartFormatter,
});
