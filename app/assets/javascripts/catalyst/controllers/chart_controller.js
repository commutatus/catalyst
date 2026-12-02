import { Controller } from "@hotwired/stimulus";

import { chartFormatter } from "catalyst/modules/chart_formatters";

function mapStrings(value, fn) {
  if (typeof value === "string") return fn(value);
  if (Array.isArray(value)) return value.map((child) => mapStrings(child, fn));
  if (value && typeof value === "object") {
    return Object.fromEntries(
      Object.entries(value).map(([key, child]) => [key, mapStrings(child, fn)]),
    );
  }
  return value;
}

export default class extends Controller {
  static values = {
    option: Object,
    theme: String,
    themeDefinition: Object,
    unit: String,
  };

  async connect() {
    this.connected = true;
    // The vendored build is UMD: importing it defines window.echarts.
    await import("echarts");
    if (!this.connected || this.chart) return;

    if (this.themeValue && this.hasThemeDefinitionValue) {
      window.echarts.registerTheme(this.themeValue, this.resolvedTheme());
    }
    this.chart = window.echarts.init(this.element, this.themeValue || null);
    this.chart.setOption(this.resolveCallbacks(this.chartOption));
    this.resizeWhenSizeChanges();
    this.element.dataset.chartReady = "true";
  }

  // ResizeObserver fires once on observe; resizing then would cut the entrance animation short.
  resizeWhenSizeChanges() {
    let { clientWidth: width, clientHeight: height } = this.element;
    this.resizeObserver = new ResizeObserver(() => {
      const { clientWidth, clientHeight } = this.element;
      if (clientWidth === width && clientHeight === height) return;

      [width, height] = [clientWidth, clientHeight];
      this.chart?.resize();
    });
    this.resizeObserver.observe(this.element);
  }

  // Canvas cannot read CSS variables, so each var(--token, fallback) in the theme is resolved
  // through a probe element, falling back to the declared fallback when the variable is undefined.
  resolvedTheme() {
    const probe = document.createElement("span");
    probe.style.display = "none";
    this.element.append(probe);
    try {
      return this.resolveColors(this.themeDefinitionValue, probe);
    } finally {
      probe.remove();
    }
  }

  resolveColors(value, probe) {
    return mapStrings(value, (string) => {
      if (!string.startsWith("var(")) return string;
      probe.style.color = string;
      if (!probe.style.color)
        return string.match(/var\([^,]+,\s*(.+)\)$/)?.[1]?.trim() || string;
      return getComputedStyle(probe).color;
    });
  }

  // Swaps "@name" sentinels for callbacks registered via registerChartFormatter.
  resolveCallbacks(value) {
    return mapStrings(value, (string) => {
      if (!string.startsWith("@")) return string;
      const formatter = chartFormatter(string.slice(1));
      if (formatter) return formatter;
      console.warn(`catalyst chart: "${string}" has no registered formatter`);
      return string;
    });
  }

  // tooltip.valueFormatter must be a function, so it is built here rather than on the server.
  get chartOption() {
    const option = this.optionValue;
    if (!this.unitValue || !option.tooltip) return option;

    const unit = this.unitValue;
    option.tooltip = {
      ...option.tooltip,
      valueFormatter: (value) => (value == null ? "-" : `${value}${unit}`),
    };
    return option;
  }

  disconnect() {
    this.connected = false;
    this.resizeObserver?.disconnect();
    this.chart?.dispose();
    this.chart = null;
    delete this.element.dataset.chartReady;
  }
}
