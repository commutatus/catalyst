import { Controller } from "@hotwired/stimulus";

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
      window.echarts.registerTheme(this.themeValue, this.themeDefinitionValue);
    }
    this.chart = window.echarts.init(this.element, this.themeValue || null);
    this.chart.setOption(this.chartOption);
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
