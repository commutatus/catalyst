import { Controller } from "@hotwired/stimulus";

// Row selection for a records table used as a form input: clicking a row toggles its checkbox
// or picks its radio button, and the header checkbox selects every row.
export default class extends Controller {
  static targets = ["input", "all"];

  connect() {
    this.sync();
  }

  toggle(event) {
    if (event.target.closest("a, button, input, label, select, textarea")) {
      return;
    }

    const input = this.inputTargets.find((target) =>
      event.currentTarget.contains(target),
    );
    if (!input || input.disabled) return;
    if (input.type === "radio" && input.checked) return;

    input.checked = !input.checked;
    input.dispatchEvent(new Event("change", { bubbles: true }));
  }

  toggleAll(event) {
    // Read once: each change below re-syncs the header checkbox.
    const checked = event.target.checked;

    this.inputTargets
      .filter((input) => !input.disabled && input.checked !== checked)
      .forEach((input) => {
        input.checked = checked;
        input.dispatchEvent(new Event("change", { bubbles: true }));
      });
    this.sync();
  }

  sync() {
    if (!this.hasAllTarget) return;

    const checked = this.inputTargets.filter((input) => input.checked).length;
    this.allTarget.checked =
      checked > 0 && checked === this.inputTargets.length;
    this.allTarget.indeterminate =
      checked > 0 && checked < this.inputTargets.length;
  }
}
