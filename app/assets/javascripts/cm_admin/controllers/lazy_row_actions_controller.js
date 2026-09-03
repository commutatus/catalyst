import { Controller } from "@hotwired/stimulus";
import { handleFetchModalClick } from "cm_admin/modules/custom_action";

const SKELETON_HTML =
  '<li><div class="lazy-row-actions-loading">' +
  '<span class="lazy-row-actions-loading-bar"></span>' +
  '<span class="lazy-row-actions-loading-bar"></span>' +
  '<span class="lazy-row-actions-loading-bar"></span>' +
  "</div></li>";

export default class extends Controller {
  static values = {
    url: String,
    kanban: Boolean,
    referrer: String,
  };

  connect() {
    this.loaded = false;
    this.abortController = null;

    this.showHandler = this.onShow.bind(this);
    this.element.addEventListener("show.bs.dropdown", this.showHandler);
  }

  disconnect() {
    this.element.removeEventListener("show.bs.dropdown", this.showHandler);
    this.abortController?.abort();
  }

  onShow() {
    if (this.loaded) return;
    this.loadItems();
  }

  async loadItems() {
    const listArea = this.element.querySelector(
      '[data-behaviour="lazy-row-actions-list"]',
    );
    if (!listArea) return;

    listArea.innerHTML = SKELETON_HTML;

    this.abortController?.abort();
    this.abortController = new AbortController();

    const url = new URL(this.urlValue, window.location.origin);
    if (this.kanbanValue) url.searchParams.set("is_kanban_view", "true");
    if (this.referrerValue) {
      url.searchParams.set("referrer", this.referrerValue);
    }

    try {
      const res = await fetch(url, {
        headers: { Accept: "text/html" },
        signal: this.abortController.signal,
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      listArea.innerHTML = await res.text();
      this.loaded = true;
      handleFetchModalClick();
    } catch (e) {
      if (e.name === "AbortError") return;
      listArea.innerHTML =
        '<li><div class="text-center p-2 text-danger">Failed to load actions</div></li>';
    }
  }
}
