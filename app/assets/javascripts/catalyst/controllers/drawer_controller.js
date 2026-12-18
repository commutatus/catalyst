import { Controller } from "@hotwired/stimulus";

// A remove stream is turned into hide() first so Bootstrap restores page scroll.
export default class extends Controller {
  connect() {
    this.drawer = bootstrap.Drawer.getOrCreateInstance(this.element);
    this.onHidden = () => this.element.remove();
    this.onBeforeStreamRender = this.beforeStreamRender.bind(this);
    this.element.addEventListener("hidden.bs.drawer", this.onHidden);
    document.addEventListener(
      "turbo:before-stream-render",
      this.onBeforeStreamRender,
    );
    this.drawer.show();
  }

  disconnect() {
    this.element.removeEventListener("hidden.bs.drawer", this.onHidden);
    document.removeEventListener(
      "turbo:before-stream-render",
      this.onBeforeStreamRender,
    );
  }

  beforeStreamRender(event) {
    const stream = event.target;
    if (stream.action !== "remove" || stream.target !== this.element.id) return;

    event.detail.render = () => this.drawer.hide();
  }
}
