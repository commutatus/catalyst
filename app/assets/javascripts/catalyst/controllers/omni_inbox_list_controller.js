import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["signal"];

  connect() {
    this.signalSeen = false;
  }

  // Broadcasts replace the signal element to nudge every open inbox to
  // reload the list with its own active filter; skip the initial render.
  signalTargetConnected() {
    if (!this.signalSeen) {
      this.signalSeen = true;
      return;
    }
    this.refresh();
  }

  refresh() {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      const frame = document.querySelector("turbo-frame#ct_conversation_list");
      if (!frame) return;
      const base = frame.getAttribute("src").split("?")[0];
      const params = new URLSearchParams();
      const q = this.element.querySelector("input[name=q]")?.value;
      const channel = this.element.querySelector("select[name=channel]")?.value;
      if (q) params.set("q", q);
      if (channel) params.set("channel", channel);
      frame.setAttribute("src", `${base}?${params}`);
      frame.reload();
    }, 300);
  }
}
