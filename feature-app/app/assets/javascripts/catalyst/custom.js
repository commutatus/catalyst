import { registerChartFormatter } from "catalyst/modules/chart_formatters";

const categoryColors = {
  Jan: "#5470c6",
  Feb: "#fac858",
  Mar: "#3ba272",
  Apr: "#ee6666",
};

// Demonstrates a registered chart formatter: referenced as "@category_colors" in chart options
// (Catalyst::Charts.js(:category_colors) in the DSL), used by the chart component preview.
registerChartFormatter(
  "category_colors",
  (params) => categoryColors[params.name] || "#5470c6",
);
