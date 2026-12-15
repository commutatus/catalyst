import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["signal", "chip"];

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

  filter(event) {
    this.chipTargets.forEach((chip) => {
      const active = chip === event.currentTarget;
      chip.classList.toggle("active", active);
      chip.setAttribute("aria-pressed", String(active));
    });
    this.refresh();
  }

  select(event) {
    this.selectedHref = event.currentTarget.getAttribute("href");
    this.highlightSelected();
  }

  highlightSelected() {
    this.element.querySelectorAll(".cm-omni-inbox__row").forEach((row) => {
      const selected = row.getAttribute("href") === this.selectedHref;
      row.classList.toggle("cm-omni-inbox__row--selected", selected);
      if (selected) row.setAttribute("aria-current", "true");
      else row.removeAttribute("aria-current");
    });
  }

  refresh() {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      const frame = document.querySelector("turbo-frame#ct_conversation_list");
      if (!frame) return;
      const base = frame.getAttribute("src").split("?")[0];
      const params = new URLSearchParams();
      const q = this.element.querySelector("input[name=q]")?.value;
      const channel = this.chipTargets.find((chip) =>
        chip.classList.contains("active"),
      )?.dataset.channel;
      if (q) params.set("q", q);
      if (channel) params.set("channel", channel);
      frame.setAttribute("src", `${base}?${params}`);
      frame.reload();
      frame.loaded?.then(() => this.highlightSelected());
    }, 300);
  }
}
