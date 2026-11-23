import { Controller } from "@hotwired/stimulus";

import { validateForm } from "cm_admin/controllers/form_validation_controller";

export default class extends Controller {
  submit(event) {
    const form = event.target;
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
