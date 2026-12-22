import { Controller } from "@hotwired/stimulus";

import { enter, leave } from "catalyst/utils/motion";

export default class extends Controller {
  static targets = ["input", "results", "status", "backdrop", "dialog"];
  static values = { url: String };

  connect() {
    this.timer = null;
    this.activeIndex = -1;
    this.abortController = null;
    this.defaultStatusHtml = this.statusTarget.innerHTML;
    this.outsideClickHandler = this.handleOutsideClick.bind(this);
    document.addEventListener("click", this.outsideClickHandler);
  }

  disconnect() {
    document.removeEventListener("click", this.outsideClickHandler);
  }

  handleOutsideClick(event) {
    if (event.target.closest('[data-open-global-search="true"]')) {
      event.preventDefault();
      this.open();
    }
  }

  onKeydown(event) {
    if ((event.metaKey || event.ctrlKey) && event.key === "k") {
      event.preventDefault();
      this.isOpen ? this.close() : this.open();
      return;
    }

    if (event.key === "Escape" && this.isOpen) {
      event.preventDefault();
      this.close();
    }
  }

  open() {
    if (this.isOpen || this.isAnotherModalOpen()) return;

    this.isOpen = true;
    this.element.style.display = "block";
    enter(this.backdropTarget, "fade");
    enter(this.dialogTarget, "slide-down");
    this.activeIndex = -1;
    requestAnimationFrame(() => this.inputTarget.focus());
  }

  isAnotherModalOpen() {
    const openModals = document.querySelectorAll(
      "dialog.dialog[open], dialog.drawer[open]",
    );
    return openModals.length > 0;
  }

  async close() {
    if (!this.isOpen) return;

    this.isOpen = false;
    clearTimeout(this.timer);
    this.abortController?.abort();
    const [backdropDone, dialogDone] = await Promise.all([
      leave(this.backdropTarget, "fade"),
      leave(this.dialogTarget, "slide-down"),
    ]);
    // Reopened while closing: keep it up and keep what was typed.
    if (!backdropDone || !dialogDone) return;

    this.element.style.display = "none";
    this.inputTarget.value = "";
    this.resultsTarget.innerHTML = "";
    this.activeIndex = -1;
    this.resetStatus();
  }

  onInput() {
    clearTimeout(this.timer);
    const searchQuery = this.inputTarget.value.trim();
    if (searchQuery.length < 2) {
      this.resultsTarget.innerHTML = "";
      this.activeIndex = -1;
      this.resetStatus();
      return;
    }

    this.showStatus("Searching...");
    this.timer = setTimeout(() => this.search(searchQuery), 300);
  }

  async search(searchQuery) {
    this.abortController?.abort();
    this.abortController = new AbortController();

    try {
      const res = await fetch(
        `${this.urlValue}?q=${encodeURIComponent(searchQuery)}`,
        {
          headers: { Accept: "text/vnd.turbo-stream.html" },
          signal: this.abortController.signal,
        },
      );

      if (!res.ok) {
        throw new Error("Search failed");
      }

      const html = await res.text();
      Turbo.renderStreamMessage(html);
      this.activeIndex = -1;
      this.hideStatus();
    } catch (e) {
      if (e.name === "AbortError") return;

      this.showStatus("Search failed");
    }
  }

  resetStatus() {
    // eslint-disable-next-line no-unsanitized/property -- restores this element's own earlier innerHTML snapshot
    this.statusTarget.innerHTML = this.defaultStatusHtml;
    this.resultsTarget.style.display = "none";
    this.statusTarget.style.display = "block";
  }

  showStatus(message) {
    this.statusTarget.textContent = message;
    this.resultsTarget.style.display = "none";
    this.statusTarget.style.display = "block";
  }

  hideStatus() {
    this.resultsTarget.style.display = "flex";
    this.statusTarget.style.display = "none";
  }

  onInputKeydown(event) {
    const items = this.resultItems;
    if (items.length === 0) return;

    switch (event.key) {
      case "ArrowDown":
        event.preventDefault();
        this.activeIndex = Math.min(this.activeIndex + 1, items.length - 1);
        this.highlightActiveItem();
        break;
      case "ArrowUp":
        event.preventDefault();
        this.activeIndex = Math.max(this.activeIndex - 1, -1);
        this.highlightActiveItem();
        break;
      case "Enter":
        event.preventDefault();
        if (this.activeIndex >= 0 && this.activeIndex < items.length) {
          const url = items[this.activeIndex].dataset.url;
          if (url) {
            this.close();
            Turbo.visit(url);
          }
        }
        break;
      default:
        break;
    }
  }

  get resultItems() {
    return this.resultsTarget.querySelectorAll(
      ".global-search__result-container",
    );
  }

  highlightActiveItem() {
    const items = this.resultItems;
    items.forEach((item, index) => {
      item.classList.toggle(
        "global-search__result-container--active",
        index === this.activeIndex,
      );
    });

    if (this.activeIndex >= 0 && items[this.activeIndex]) {
      items[this.activeIndex].scrollIntoView({ block: "nearest" });
    }
  }

  navigateResult(event) {
    if (event.target.closest("a")) return;

    const url = event.currentTarget.dataset.url;
    if (url) {
      this.close();
      Turbo.visit(url);
    }
  }
}
