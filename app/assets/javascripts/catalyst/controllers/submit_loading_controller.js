import { Controller } from "@hotwired/stimulus";

// Marks the submit button as loading while a form submission is in flight.
// The button stays in place (aria-busy + aria-disabled) so focus isn't lost
// and the layout doesn't shift; aria-disabled alone doesn't block implicit
// submission (Enter in a field), so the submitting flag on the form guards
// against a second submit. These forms perform full page loads, so the
// loading state clears when the response renders; the pageshow handler
// restores it if the browser serves this page from the back/forward cache.
export default class extends Controller {
  static targets = ["submit"];

  connect() {
    this.restore = this.restore.bind(this);
    window.addEventListener("pageshow", this.restore);
  }

  disconnect() {
    window.removeEventListener("pageshow", this.restore);
  }

  start(event) {
    if (event.defaultPrevented) return;
    if (this.element.dataset.submitting === "true") {
      event.preventDefault();
      return;
    }
    this.element.dataset.submitting = "true";
    this.submitTargets.forEach((button) => {
      button.setAttribute("aria-busy", "true");
      button.setAttribute("aria-disabled", "true");
    });
  }

  restore() {
    delete this.element.dataset.submitting;
    this.submitTargets.forEach((button) => {
      button.removeAttribute("aria-busy");
      button.removeAttribute("aria-disabled");
    });
  }
}
