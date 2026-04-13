import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "results", "status"];
  static values = { url: String };

  connect() {
    this.timer = null;
  }

  onKeydown(event) {
    if ((event.metaKey || event.ctrlKey) && event.key === "k") {
      event.preventDefault();
      this.element.style.display === "block" ? this.close() : this.open();
      return;
    }

    if (event.key === "Escape" && this.element.style.display === "block") {
      event.preventDefault();
      this.close();
    }
  }

  open() {
    this.element.style.display = "block";
    requestAnimationFrame(() => this.inputTarget.focus());
  }

  close() {
    clearTimeout(this.timer);
    this.element.style.display = "none";
    this.inputTarget.value = "";
    this.resultsTarget.innerHTML = "";
    this.showStatus("Start typing to search across all entities...");
  }

  onInput() {
    clearTimeout(this.timer);
    const searchQuery = this.inputTarget.value.trim();
    if (searchQuery.length < 2) {
      this.resultsTarget.innerHTML = "";
      this.showStatus("Start typing to search across all entities...");
      return;
    }

    this.showStatus("Searching...");
    this.timer = setTimeout(() => this.search(searchQuery), 300);
  }

  async search(searchQuery) {
    try {
      const res = await fetch(
        `${this.urlValue}?q=${encodeURIComponent(searchQuery)}`,
        {
          headers: { Accept: "text/vnd.turbo-stream.html" }
        }
      );

      if (!res.ok) {
        throw new Error("Search failed");
      }

      const html = await res.text();
      Turbo.renderStreamMessage(html);

      setTimeout(() => {
        if (this.resultsTarget.textContent.trim() === "") {
          this.showStatus("No results found");
        } else {
          this.hideStatus();
        }
      }, 100);
    } catch (e) {
      this.showStatus("Search failed");
    }
  }

  showStatus(message) {
    this.statusTarget.textContent = message;
    this.resultsTarget.style.display = "none";
    this.statusTarget.style.display = "flex";
  }

  hideStatus() {
    this.resultsTarget.style.display = "flex";
    this.statusTarget.style.display = "none";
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
