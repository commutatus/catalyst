import { Controller } from "@hotwired/stimulus";

import { recordOnboardingEvent } from "catalyst/utils/onboarding";

// A new feature's popover beside its sidebar entry: it opens by itself once, then from the New badge.
export default class extends Controller {
  static targets = ["popover", "badge"];
  static values = { key: String, announced: Boolean };

  connect() {
    const tourRunning = new URLSearchParams(window.location.search).has(
      "ct_tour",
    );
    if (!this.announcedValue && !tourRunning)
      this.timer = setTimeout(() => this.show(), 600);
  }

  disconnect() {
    clearTimeout(this.timer);
  }

  toggle(event) {
    event.preventDefault();
    if (this.popoverTarget.hidden) {
      this.show();
    } else {
      this.popoverTarget.hidden = true;
    }
  }

  show() {
    const { right, top } = this.element
      .querySelector(".menu-item")
      .getBoundingClientRect();
    Object.assign(this.popoverTarget.style, {
      left: `${right + 8}px`,
      top: `${top}px`,
    });
    this.popoverTarget.hidden = false;
    if (!this.announcedValue) {
      this.announcedValue = true;
      recordOnboardingEvent(this.keyValue, "announce");
    }
  }

  closeOnOutsideClick(event) {
    if (!this.element.contains(event.target)) this.popoverTarget.hidden = true;
  }

  async dismiss() {
    await recordOnboardingEvent(this.keyValue, "dismiss");
    this.popoverTarget.remove();
    this.badgeTarget.remove();
  }
}
