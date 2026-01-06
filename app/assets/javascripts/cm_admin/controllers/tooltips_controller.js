import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    this.tooltipInstances = [];
    this.overflowHandlers = [];

    this.initialize();

    this.beforeCacheHandler = () => this.dispose();
    document.addEventListener("turbo:before-cache", this.beforeCacheHandler);
  }

  disconnect() {
    document.removeEventListener("turbo:before-cache", this.beforeCacheHandler);
    this.dispose();
  }

  initialize() {
    const bs = window.bootstrap;
    if (!bs?.Tooltip) return;

    this.element
      .querySelectorAll('[data-bs-toggle="tooltip"]')
      .forEach((el) => {
        this.tooltipInstances.push(new bs.Tooltip(el));
      });

    this.element
      .querySelectorAll('[data-overflow-tooltip="true"]')
      .forEach((el) => {
        const onMouseEnter = () => {
          const isOverflowing = el.scrollWidth > el.clientWidth;
          if (!isOverflowing) {
            const existing = bs.Tooltip.getInstance(el);
            if (existing) existing.dispose();
            return;
          }

          const instance = bs.Tooltip.getOrCreateInstance(el, {
            trigger: "manual",
            placement: el.getAttribute("data-bs-placement") || "top",
          });
          instance.show();
        };

        const onMouseLeave = () => {
          const instance = bs.Tooltip.getInstance(el);
          if (instance) instance.hide();
        };

        el.addEventListener("mouseenter", onMouseEnter);
        el.addEventListener("mouseleave", onMouseLeave);

        this.overflowHandlers.push({ el, onMouseEnter, onMouseLeave });
      });
  }

  dispose() {
    const bs = window.bootstrap;

    this.overflowHandlers.forEach(({ el, onMouseEnter, onMouseLeave }) => {
      el.removeEventListener("mouseenter", onMouseEnter);
      el.removeEventListener("mouseleave", onMouseLeave);

      if (bs?.Tooltip) {
        const instance = bs.Tooltip.getInstance(el);
        if (instance) instance.dispose();
      }
    });
    this.overflowHandlers = [];

    this.tooltipInstances.forEach((instance) => instance.dispose());
    this.tooltipInstances = [];

    if (bs?.Tooltip) {
      this.element
        .querySelectorAll('[data-bs-toggle="tooltip"]')
        .forEach((el) => {
          const instance = bs.Tooltip.getInstance(el);
          if (instance) instance.dispose();
        });
    }
  }
}
