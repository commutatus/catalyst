import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["tabsContainer"];

  connect() {
    this.scrollActiveTabIntoView();
  }

  // Scroll active tab into view on mobile when page loads
  scrollActiveTabIntoView() {
    const activeTab =
      this.tabsContainerTarget?.querySelector(".nav-link.active");

    if (activeTab) {
      activeTab.scrollIntoView({
        behavior: "instant",
        inline: "center",
        block: "nearest",
      });
    }
  }
}
