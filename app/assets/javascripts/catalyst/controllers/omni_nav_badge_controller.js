import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["signal", "badge"];

  connect() {
    this.signalSeen = false;
  }

  // Broadcasts replace the signal element to nudge every open page to
  // refetch its own unread badge; skip the initial render.
  signalTargetConnected() {
    if (!this.signalSeen) {
      this.signalSeen = true;
      return;
    }
    this.refresh();
  }

  refresh() {
    clearTimeout(this.timer);
    this.timer = setTimeout(async () => {
      const url = this.badgeTarget.dataset.refreshUrl;
      if (!url) return;

      const response = await fetch(url, { headers: { accept: "text/html" } });
      if (!response.ok) return;

      const parsed = new DOMParser().parseFromString(
        await response.text(),
        "text/html",
      );
      const incoming = parsed.querySelector("#cm_nav_unread_badge");
      const badge = this.badgeTarget.querySelector("#cm_nav_unread_badge");
      if (!incoming || !badge) return;

      badge.hidden = incoming.hidden;
      for (const selector of [".menu-name", ".cm-nav-unread-count"]) {
        badge.querySelector(selector).textContent =
          incoming.querySelector(selector).textContent;
      }
    }, 500);
  }
}
