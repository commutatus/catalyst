import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = {
    modelName: String,
    tableName: String,
    actionName: String,
    recordId: String,
  };

  connect() {
    this.modalElement = document.getElementById("discardConfirmModal");
    if (this.modalElement) {
      const confirmBtn = this.modalElement.querySelector(
        "[data-discard-modal-confirm]",
      );
      if (confirmBtn && !confirmBtn.dataset.discardBound) {
        confirmBtn.dataset.discardBound = "true";
        confirmBtn.addEventListener("click", () => this.confirm());
      }
    }
  }

  disconnect() {}

  discard(event) {
    event.preventDefault();
    if (this.modalElement && window.bootstrap) {
      this.showConfirmModal();
    } else {
      this.performDiscard();
    }
  }

  showConfirmModal() {
    this.modalInstance = new window.bootstrap.Modal(this.modalElement, {
      backdrop: "static",
    });
    this.modalInstance.show();
  }

  confirm() {
    const modal = document.getElementById("discardConfirmModal");
    const confirmBtn = modal?.querySelector("[data-discard-modal-confirm]");
    if (confirmBtn) confirmBtn.disabled = true;

    this.performDiscard();
    if (this.modalInstance) this.modalInstance.hide();
  }

  performDiscard() {
    this.resetForm();
    const form =
      this.element.closest("form") ||
      document.querySelector(".form-page form");
    if (form && form.dataset.controller?.includes("progressive-form")) {
      form.addEventListener(
        "cm:progressive:autosave-idle",
        () => this.clearProgressiveStateAndNavigate(),
        { once: true },
      );
      form.dispatchEvent(
        new CustomEvent("cm:progressive:discard", { bubbles: true }),
      );
    } else {
      this.clearProgressiveStateAndNavigate();
    }
  }

  resetForm() {
    const form =
      this.element.closest("form") ||
      document.querySelector(".form-page form");
    if (form) form.reset();
  }

  clearProgressiveStateAndNavigate() {
    if (this.modelNameValue && this.actionNameValue) {
      this.clearProgressiveState().finally(() => this.navigateAfterDiscard());
    } else {
      this.navigateAfterDiscard();
    }
  }

  clearProgressiveState() {
    const csrfToken = document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");

    return fetch("/cm_admin/cm_api/clear_progressive_form", {
      method: "DELETE",
      headers: {
        "X-CSRF-Token": csrfToken,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body: new URLSearchParams({
        model_name: this.modelNameValue || "",
        action_name: this.actionNameValue || "",
        record_id: this.recordIdValue || "",
      }),
    }).catch(() => {});
  }

  navigateAfterDiscard() {
    const formUrl = this.formUrl();
    if (formUrl) {
      return Turbo.visit(formUrl);
    }

    const form = this.element.closest("form");
    const referrerField = form?.querySelector('input[name="referrer"]');
    const referrerUrl = referrerField?.value || null;
    const defaultRedirect = window.cmAdminConfig?.defaultRedirectPath;

    if (referrerUrl) {
      return Turbo.visit(referrerUrl);
    }

    if (defaultRedirect) {
      const onFetchResponse = (event) => {
        if (event.detail.fetchResponse.statusCode >= 500) {
          event.preventDefault();
          Turbo.visit(defaultRedirect);
        }
      };
      document.addEventListener(
        "turbo:before-fetch-response",
        onFetchResponse,
        { once: true },
      );
    }
    window.history.back();
  }

  formUrl() {
    if (!this.modelNameValue) return null;
    const path = this.tableNameValue || `${this.modelNameValue}s`;
    if (this.actionNameValue === "edit" && this.recordIdValue) {
      return `/cm_admin/${path}/${this.recordIdValue}/edit`;
    }
    return `/cm_admin/${path}/new`;
  }
}
