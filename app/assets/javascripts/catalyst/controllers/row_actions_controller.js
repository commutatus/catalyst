import { Controller } from "@hotwired/stimulus";
import { Turbo } from "@hotwired/turbo-rails";

export default class extends Controller {
  static targets = ["list"];

  static values = {
    url: String,
    kanban: Boolean,
    referrer: String,
  };

  connect() {
    this.loaded = false;
    this.abortController = null;
    this.skeletonHtml = this.listTarget.innerHTML;

    this.showHandler = this.onShow.bind(this);
    this.element.addEventListener("show.bs.menu", this.showHandler);
  }

  disconnect() {
    this.element.removeEventListener("show.bs.menu", this.showHandler);
    this.abortController?.abort();
  }

  onShow() {
    if (this.loaded) return;
    this.loadItems();
  }

  async loadItems() {
    const listArea = this.listTarget;
    if (!listArea) return;

    // eslint-disable-next-line no-unsanitized/property -- skeleton captured from this element's own innerHTML at connect()
    listArea.innerHTML = this.skeletonHtml;

    this.abortController?.abort();
    this.abortController = new AbortController();

    const url = new URL(this.urlValue, window.location.origin);
    if (this.kanbanValue) url.searchParams.set("is_kanban_view", "true");
    if (this.referrerValue) {
      url.searchParams.set("referrer", this.referrerValue);
    }

    try {
      const res = await fetch(url, {
        headers: { Accept: "text/vnd.turbo-stream.html" },
        signal: this.abortController.signal,
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      Turbo.renderStreamMessage(await res.text());
      this.loaded = true;
    } catch (e) {
      if (e.name === "AbortError") return;
      listArea.innerHTML =
        '<li><div class="text-center p-3 fg-danger">Failed to load actions</div></li>';
    }
  }
}
