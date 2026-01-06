import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["sidebarContainer", "sidebar", "toggleButton"];

  toggleSidebar() {
    if (!this.hasSidebarTarget || !this.hasToggleButtonTarget) return;

    const sidebar = this.sidebarTarget;
    const toggleButton = this.toggleButtonTarget;

    const barsIcon = toggleButton.querySelector(".fa-bars");
    const timesIcon = toggleButton.querySelector(".fa-times");

    sidebar.classList.toggle("open");

    if (sidebar.classList.contains("open")) {
      barsIcon?.classList.add("hidden");
      timesIcon?.classList.remove("hidden");
    } else {
      barsIcon?.classList.remove("hidden");
      timesIcon?.classList.add("hidden");
    }
  }
}
