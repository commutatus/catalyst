import { Controller } from "@hotwired/stimulus";
import { chartFormatter } from "cm_admin/modules/chart_formatters";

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

  // A ResizeObserver reports the element's size as soon as it starts observing, and resizing right after
  // the first render cuts the entrance animation short, so only a real change in size resizes the chart.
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

  // Theme colours written as var(--token, fallback) are drawn from Bootstrap's CSS variables, so
  // charts follow the app's theme — and dark mode through light-dark(). Canvas cannot read CSS
  // variables, so a probe element resolves each one to its computed colour; a variable the page
  // does not define (e.g. another Bootstrap version) resolves to the declaration's fallback.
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
    if (typeof value === "string") {
      if (!value.startsWith("var(")) return value;
      probe.style.color = value;
      if (!probe.style.color)
        return value.match(/var\([^,]+,\s*(.+)\)$/)?.[1]?.trim() || value;
      return getComputedStyle(probe).color;
    }
    if (Array.isArray(value))
      return value.map((child) => this.resolveColors(child, probe));
    if (value && typeof value === "object") {
      return Object.fromEntries(
        Object.entries(value).map(([key, child]) => [
          key,
          this.resolveColors(child, probe),
        ]),
      );
    }
    return value;
  }

  // "@name" strings in the option stand for JavaScript callbacks the host app registered (see
  // cm_admin/modules/chart_formatters.js): ECharts needs real functions, which JSON cannot carry,
  // so each sentinel is swapped for its function here. An unregistered name warns and stays a
  // string, so a typo shows a literal label instead of failing silently.
  resolveCallbacks(value) {
    if (typeof value === "string") {
      if (!value.startsWith("@")) return value;
      const formatter = chartFormatter(value.slice(1));
      if (formatter) return formatter;
      console.warn(`cm-admin chart: "${value}" has no registered formatter`);
      return value;
    }
    if (Array.isArray(value))
      return value.map((child) => this.resolveCallbacks(child));
    if (value && typeof value === "object") {
      return Object.fromEntries(
        Object.entries(value).map(([key, child]) => [
          key,
          this.resolveCallbacks(child),
        ]),
      );
    }
    return value;
  }

  // ECharts only accepts a function for tooltip.valueFormatter, so it is built here from the unit.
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
