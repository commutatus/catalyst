// Chart options are JSON, so callbacks are registered here and referenced as "@name"
// (Catalyst::Charts.js(:name) in the DSL). Register in the host app's catalyst/custom.js:
//
//   registerChartFormatter("statusColors", (params) => colors[params.name] || "#5470c6");
const chartFormatters = {};

export function registerChartFormatter(name, formatter) {
  chartFormatters[name] = formatter;
}

export function chartFormatter(name) {
  return chartFormatters[name];
}

// For non-module host scripts.
window.Catalyst = Object.assign(window.Catalyst || {}, {
  registerChartFormatter,
});
