import { Controller } from "@hotwired/stimulus";

import { validateForm } from "catalyst/controllers/form_validation_controller";
import { hasPendingUploads } from "catalyst/utils/upload_form_state";

export default class extends Controller {
  submit(event) {
    // The dialog footer submit button sits outside the <form>, so resolve the
    // form from the click target or fall back to the enclosing dialog.
    const form =
      event.target.closest?.("form") ??
      this.element.closest(".dialog")?.querySelector("form");
    if (!form) return;
    // aria-disabled doesn't block implicit submission (Enter in a field),
    // so guard against a second submit while one is already in flight.
    if (
      hasPendingUploads(form) ||
      this.submitButton()?.hasAttribute("aria-disabled")
    ) {
      event.preventDefault();
      return;
    }
    form.querySelectorAll('[data-converted-time="true"]').forEach((el) => {
      const utcValue = el.getAttribute("data-utc-value");
      if (utcValue) el.value = utcValue;
    });
    if (validateForm(form).length > 0) event.preventDefault();
  }

  submitStart() {
    this.toggleButtons(true);
  }

  submitEnd() {
    this.toggleButtons(false);
  }

  toggleButtons(submitting) {
    const button = this.submitButton();
    if (!button) return;
    if (submitting) {
      button.setAttribute("aria-busy", "true");
      button.setAttribute("aria-disabled", "true");
    } else {
      button.removeAttribute("aria-busy");
      button.removeAttribute("aria-disabled");
    }
  }

  submitButton() {
    return this.element
      .closest(".dialog")
      ?.querySelector('[data-behaviour="custom_form_submit"]');
  }
}
