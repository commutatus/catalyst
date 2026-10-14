import { Controller } from "@hotwired/stimulus";

// Persists the target progressive step index in the session (via the existing
// autosave endpoint) and then navigates to the form URL. Step is kept out of
// the URL query string, so it must be written to the session first.
export default class extends Controller {
  static values = {
    index: Number,
    url: String,
    modelName: String,
    actionName: String,
    recordId: String,
  };

  async go(event) {
    event.preventDefault();
    await this.persistStep();
    if (window.Turbo) {
      window.Turbo.visit(this.urlValue);
    } else {
      window.location.href = this.urlValue;
    }
  }

  persistStep() {
    const csrfToken = document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");
    const body = new URLSearchParams({
      target_step: this.indexValue,
      model_name: this.modelNameValue,
      action_name: this.actionNameValue,
      record_id: this.recordIdValue || "",
    });
    return fetch("/cm_admin/cm_api/save_progressive_form", {
      method: "POST",
      headers: {
        "X-CSRF-Token": csrfToken,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body,
    }).catch(() => {});
  }
}
