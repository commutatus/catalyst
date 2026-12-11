import { Controller } from "@hotwired/stimulus";

import {
  formHasUnsavedChanges,
  markFormSaved,
} from "catalyst/controllers/unsaved_changes_controller";

export default class extends Controller {
  static values = {
    formId: String,
  };

  discard(event) {
    event.preventDefault();
    if (this.hasUnsavedChanges()) {
      if (!this.confirmDiscard()) return;
    }
    this.resetForm();
    this.clearProgressiveStateAndNavigate();
  }

  hasUnsavedChanges() {
    const form = this.element.closest("form");
    // Progressive drafts can contain values from steps outside the rendered form.
    if (form?.dataset.ctProgressiveHasDraft === "true") return true;

    return formHasUnsavedChanges(form);
  }

  confirmDiscard() {
    return confirm(
      "You have unsaved changes. Are you sure you want to discard them?",
    );
  }

  resetForm() {
    const form = this.element.closest("form");
    if (form) {
      form.reset();
      markFormSaved(form);
    }
  }

  clearProgressiveStateAndNavigate() {
    if (this.formIdValue) {
      this.clearProgressiveState().finally(() => this.navigateAfterDiscard());
    } else {
      this.navigateAfterDiscard();
    }
  }

  clearProgressiveState() {
    const csrfToken = document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");

    const mountPath = window.catalystConfig.mountPath;

    return fetch(`${mountPath}/ct_api/clear_progressive_form`, {
      method: "DELETE",
      headers: {
        "X-CSRF-Token": csrfToken,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: new URLSearchParams({ form_id: this.formIdValue }),
    }).catch(() => {});
  }

  navigateAfterDiscard() {
    const form = this.element.closest("form");
    const referrerField = form?.querySelector('input[name="referrer"]');
    const referrerUrl = referrerField?.value || null;
    const defaultRedirect = window.catalystConfig?.defaultRedirectPath;

    if (referrerUrl) {
      return Turbo.visit(referrerUrl);
    }

    if (defaultRedirect) {
      const cleanup = () => {
        document.removeEventListener(
          "turbo:before-fetch-response",
          onFetchResponse,
        );
        document.removeEventListener("turbo:load", cleanup);
      };
      const onFetchResponse = (event) => {
        if (event.detail.fetchResponse.statusCode >= 500) {
          event.preventDefault();
          Turbo.visit(defaultRedirect);
        }
        cleanup();
      };
      document.addEventListener("turbo:before-fetch-response", onFetchResponse);
      document.addEventListener("turbo:load", cleanup);
    }
    window.history.back();
  }
}
