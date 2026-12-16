import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

// Drives inline editing for index table cells and show page fields.
// - input: click to edit, Enter/blur saves, Esc cancels
// - dropdown: click to edit, change submits, Esc/blur cancels
// - toggle: change submits, errors revert the switch
// Every save is gated behind a confirmation modal to prevent accidental edits.
export default class extends Controller {
  static targets = ["display", "value", "editor", "error"];
  static values = {
    url: String,
    field: String,
    model: String,
    param: String,
    type: String,
    label: String,
  };

  connect() {
    this.submitting = false;
    this.cancelled = false;
    this.savedValue = this.currentValue();
  }

  disconnect() {
    bootstrap.Dialog.getInstance(this.confirmModalEl)?.dispose();
  }

  edit(event) {
    event.preventDefault();
    event.stopPropagation();
    if (this.typeValue === "toggle" || this.submitting) return;

    this.hideError();
    this.displayTarget.hidden = true;
    this.editorTarget.hidden = false;
    this.editorTarget.focus();
    if (this.editorTarget.select) this.editorTarget.select();
  }

  keydown(event) {
    if (event.key === "Escape") {
      event.preventDefault();
      this.cancelled = true;
      this.cancel();
    } else if (event.key === "Enter" && this.typeValue === "input") {
      event.preventDefault();
      this.submit();
    }
  }

  blur() {
    if (this.cancelled) {
      this.cancelled = false;
      return;
    }
    if (this.submitting || this.typeValue === "toggle") return;

    if (
      this.typeValue === "input" &&
      this.editorTarget.value !== this.savedValue
    ) {
      this.submit();
    } else {
      this.cancel();
    }
  }

  cancel() {
    if (this.typeValue === "toggle") {
      this.editorTarget.checked = this.savedValue;
      return;
    }
    this.editorTarget.value = this.savedValue;
    this.closeEditor();
    this.hideError();
  }

  async submit() {
    if (this.submitting || !this.hasUrlValue || !this.hasFieldValue) return;

    const value =
      this.typeValue === "toggle"
        ? this.editorTarget.checked
        : this.editorTarget.value;
    if (value === this.savedValue) {
      this.cancel();
      return;
    }

    this.submitting = true;
    this.hideError();

    try {
      if (!(await this.confirmChange())) {
        this.cancel();
        return;
      }

      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          Accept: "application/json",
          "X-CSRF-Token": this.csrfToken(),
        },
        body: JSON.stringify({
          [this.paramValue]: { [this.fieldValue]: value },
          inline_field: this.fieldValue,
          inline_model: this.modelValue,
        }),
      });
      const data = await response.json().catch(() => ({}));

      if (response.ok && !response.redirected) {
        this.savedValue = value;
        this.applySuccess(data);
      } else {
        this.applyError(data.message || data.error || "Update failed");
      }
    } catch (_error) {
      this.applyError("Update failed");
    } finally {
      this.submitting = false;
    }
  }

  applySuccess(data) {
    if (this.hasValueTarget && data.display != null) {
      // eslint-disable-next-line no-unsanitized/property -- display is rendered and HTML-escaped by the server's update action
      this.valueTarget.innerHTML = data.display;
    }
    if (this.typeValue !== "toggle") {
      this.editorTarget.value = this.savedValue;
      this.closeEditor();
    }
    this.toast(data.message || "Saved");
  }

  applyError(message) {
    if (this.typeValue === "toggle")
      this.editorTarget.checked = this.savedValue;

    if (this.hasErrorTarget) {
      this.errorTarget.textContent = message;
      this.errorTarget.hidden = false;
    } else {
      this.toast(message, "alert");
    }
  }

  closeEditor() {
    if (this.hasEditorTarget) this.editorTarget.hidden = true;
    if (this.hasDisplayTarget) this.displayTarget.hidden = false;
  }

  hideError() {
    if (this.hasErrorTarget) {
      this.errorTarget.textContent = "";
      this.errorTarget.hidden = true;
    }
  }

  confirmChange() {
    return new Promise((resolve) => {
      const modal = this.confirmModal();
      modal
        .querySelector(".inline-edit__confirm-body")
        .replaceChildren(...this.confirmMessage());

      // The modal is shared, so drop this save's listeners once it settles.
      const listeners = new AbortController();
      const finish = (confirmed) => {
        listeners.abort();
        resolve(confirmed);
      };

      modal.querySelector("[data-inline-edit-confirm]").addEventListener(
        "click",
        () => {
          finish(true);
          bootstrap.Dialog.getInstance(modal)?.hide();
        },
        { signal: listeners.signal },
      );
      modal.addEventListener("hidden.bs.dialog", () => finish(false), {
        signal: listeners.signal,
      });
      bootstrap.Dialog.getOrCreateInstance(modal).show();
    });
  }

  // The modal is rendered once per page by the layout and shared
  // across all editable values — only the body text is swapped per save.
  confirmModal() {
    if (!this.confirmModalEl) {
      this.confirmModalEl = document.querySelector(
        ".inline-edit__confirm-modal",
      );
    }
    return this.confirmModalEl;
  }

  confirmMessage() {
    const strong = (text) => {
      const element = document.createElement("strong");
      element.textContent = text;
      return element;
    };
    return [
      "You're about to change ",
      strong(this.labelValue || this.fieldValue),
      " to ",
      strong(this.pendingDisplayValue()),
      ". Continue?",
    ];
  }

  pendingDisplayValue() {
    if (this.typeValue === "toggle") {
      return this.editorTarget.checked ? "Yes" : "No";
    }
    if (this.typeValue === "dropdown") {
      return (
        this.editorTarget.options[this.editorTarget.selectedIndex]?.text ||
        this.editorTarget.value
      );
    }
    return this.editorTarget.value.trim() === ""
      ? "(blank)"
      : this.editorTarget.value;
  }

  currentValue() {
    if (!this.hasEditorTarget) return null;
    return this.typeValue === "toggle"
      ? this.editorTarget.checked
      : this.editorTarget.value;
  }

  csrfToken() {
    return document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");
  }

  toast(message, type = "success") {
    if (typeof window.toastMessage === "function") {
      window.toastMessage(message, type);
    }
  }
}
