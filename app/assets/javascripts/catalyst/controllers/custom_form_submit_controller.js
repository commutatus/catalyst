import { Controller } from "@hotwired/stimulus";

import { validateForm } from "cm_admin/controllers/form_validation_controller";

import { hasPendingUploads } from "cm_admin/utils/upload_form_state";

export default class extends Controller {
  submit(event) {
    // The dialog footer submit button sits outside the <form>, so resolve the
    // form from the click target or fall back to the enclosing dialog.
    const form =
      event.target.closest?.("form") ??
      this.element.closest(".dialog")?.querySelector("form");
    if (!form) return;
    if (hasPendingUploads(form)) {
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
    const dialog = this.element.closest(".dialog");
    dialog
      ?.querySelector('[data-behaviour="custom_form_submit"]')
      ?.classList.toggle("visually-hidden", submitting);
    dialog
      ?.querySelector('[data-behaviour="custom_form_submit_spinner"]')
      ?.classList.toggle("visually-hidden", !submitting);
  }
}
