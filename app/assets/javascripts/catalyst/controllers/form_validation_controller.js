import { Controller } from "@hotwired/stimulus";

function filterActiveLexxyEditor(editor) {
  const nestedField = editor.closest(".nested-fields");
  if (!nestedField) return true;
  return (
    nestedField.querySelector(".destroy-field")?.value !== "1" &&
    nestedField.offsetParent !== null &&
    !nestedField.closest(".hidden")
  );
}

export function buildE164Number(iti, nationalNumber) {
  const dialCode = iti.getSelectedCountryData().dialCode;
  return `+${dialCode}${nationalNumber.replace(/\D/g, "").replace(/^0+/, "")}`;
}

export function syncTelInputsToE164(form) {
  if (!form) return;
  form.querySelectorAll('input[type="tel"]').forEach((input) => {
    const iti = input.itiInstance;
    if (!iti) return;
    const name = input.name || input.dataset.originalName;
    if (!name) return;
    const value = input.value.trim();
    let formatted = "";
    if (value) {
      try {
        formatted = window.intlTelInputUtils
          ? iti.getNumber(window.intlTelInputUtils.numberFormat.E164)
          : buildE164Number(iti, value);
      } catch (_) {
        formatted = buildE164Number(iti, value);
      }
    }
    let hidden = input.parentElement.querySelector(
      `input[type="hidden"][name="${CSS.escape(name)}"]`,
    );
    if (!hidden) {
      hidden = document.createElement("input");
      hidden.type = "hidden";
      hidden.name = name;
      input.parentElement.appendChild(hidden);
      input.removeAttribute("name");
      input.dataset.originalName = name;
    }
    hidden.value = formatted;
  });
}

function showRequiredMessage(control) {
  const formField = control.closest(".form-field");
  if (formField?.querySelector(".invalid-feedback")) return;
  const label =
    formField?.querySelector(".field-label")?.textContent.trim() ||
    control.labels?.[0]?.textContent.trim() ||
    "This field";
  const message = document.createElement("div");
  message.className = "invalid-feedback d-block";
  message.dataset.ctRequiredMessage = "";
  message.textContent = `${label} is required`;
  if (formField) formField.append(message);
  else control.after(message);
}

export function validateForm(element) {
  if (!element) return [];
  const errors = [];

  element
    .querySelectorAll("[data-ct-required-message]")
    .forEach((message) => message.remove());

  syncTelInputsToE164(element);

  const inDestroyedNestedField = (field) => {
    const nestedField = field.closest(".nested-fields");
    return nestedField?.querySelector(".destroy-field")?.value === "1";
  };
  element
    .querySelectorAll("input.required, textarea.required")
    .forEach((field) => {
      if (inDestroyedNestedField(field)) return;
      // File inputs are hidden inputs whose visible UI is a sibling, so they
      // only need to be outside `.hidden` containers. The input itself carries
      // `.hidden`, so only hidden ancestors count here.
      if (field.type === "file") {
        if (field.parentElement?.closest(".hidden")) return;
      } else if (field.getClientRects().length === 0) {
        return;
      }
      field.classList.remove("is-invalid");
      const uploadWrapper =
        field.type === "file"
          ? field.closest('[data-field-type$="file_upload"]')
          : null;
      const fileLabel = uploadWrapper?.querySelector(".ct-file-upload-label");
      fileLabel?.classList.remove("is-invalid");
      let empty = !field.value.trim();
      if (empty && uploadWrapper) {
        empty = !uploadWrapper.querySelector(
          '[data-section="destroy-attachment"]:not(.hidden)',
        );
      }
      if (!empty) return;
      field.classList.add("is-invalid");
      if (fileLabel) {
        fileLabel.classList.add("is-invalid");
        errors.push(fileLabel);
      } else {
        errors.push(field);
      }
      showRequiredMessage(fileLabel || field);
    });

  element.querySelectorAll(".combobox-toggle.required").forEach((field) => {
    if (inDestroyedNestedField(field) || field.closest(".hidden")) return;
    field.classList.toggle("is-invalid", !field.value);
    if (field.value) return;
    errors.push(field);
    showRequiredMessage(field);
  });

  element.querySelectorAll(".nested_input_validation").forEach((field) => {
    const target = field.parentElement?.parentElement?.querySelector(
      `.${field.dataset.className}`,
    );
    target?.classList.toggle("hidden", Boolean(field.value.trim()));
    if (field.value.trim()) return;
    target?.classList.remove("hidden");
    errors.push(target || field);
  });

  if (errors.length > 0) {
    errors.sort((a, b) =>
      a.compareDocumentPosition(b) & Node.DOCUMENT_POSITION_FOLLOWING ? -1 : 1,
    );
    const firstErrorField =
      errors[0].closest(".form-field, .form-floating") || errors[0];
    firstErrorField.scrollIntoView({ behavior: "smooth", block: "center" });
  }

  return errors;
}

export default class extends Controller {
  connect() {
    if (window.ctFormValidationController) return;
    window.ctFormValidationController = this;
    this.onClick = this.onClick.bind(this);
    this.onTurboSubmitEnd = () => this.resetButtons();
    document.addEventListener("click", this.onClick);
    document.addEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    this.onPageShow = () => this.resetButtons();
    window.addEventListener("pageshow", this.onPageShow);

    this.onFormInput = this.onFormInput.bind(this);
    this.onBeforeVisit = this.onBeforeVisit.bind(this);
    this.refreshLeaveGuard = this.refreshLeaveGuard.bind(this);
    this.onSubmit = this.onSubmit.bind(this);
    this.onBeforeUnload = this.onBeforeUnload.bind(this);
    document.addEventListener("input", this.onFormInput);
    document.addEventListener("submit", this.onSubmit, true);
    document.addEventListener("turbo:before-visit", this.onBeforeVisit);
    document.addEventListener("turbo:render", this.refreshLeaveGuard);
    this.refreshLeaveGuard();
  }

  disconnect() {
    if (window.ctFormValidationController !== this) return;
    window.ctFormValidationController = null;
    document.removeEventListener("click", this.onClick);
    document.removeEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    window.removeEventListener("pageshow", this.onPageShow);
    document.removeEventListener("input", this.onFormInput);
    document.removeEventListener("submit", this.onSubmit, true);
    document.removeEventListener("turbo:before-visit", this.onBeforeVisit);
    document.removeEventListener("turbo:render", this.refreshLeaveGuard);
    if (this.leaveGuardSet) {
      window.removeEventListener("beforeunload", this.onBeforeUnload);
      this.leaveGuardSet = false;
    }
  }

  onFormInput(event) {
    if (event.target.matches?.("input, textarea, select")) {
      window.hasUnsavedChanges = true;
    }
  }

  onSubmit(event) {
    if (event.target.matches?.("[data-ct-progressive-form]")) {
      syncTelInputsToE164(event.target);
      this.setConvertedTimes(event.target);
      window.hasUnsavedChanges = false;
    }
  }

  onBeforeVisit(event) {
    if (!document.querySelector(".form-page")) return;
    if (document.querySelector("[data-ct-progressive-form]")) return;
    if (!window.hasUnsavedChanges) return;
    const confirmed = confirm(
      "You have unsaved changes. Are you sure you want to leave this page?",
    );
    if (!confirmed) event.preventDefault();
    window.hasUnsavedChanges = false;
  }

  refreshLeaveGuard() {
    const shouldGuard =
      document.querySelector(".form-page") !== null &&
      !document.querySelector("[data-ct-progressive-form]");
    if (shouldGuard && !this.leaveGuardSet) {
      window.addEventListener("beforeunload", this.onBeforeUnload);
      this.leaveGuardSet = true;
    } else if (!shouldGuard && this.leaveGuardSet) {
      window.removeEventListener("beforeunload", this.onBeforeUnload);
      this.leaveGuardSet = false;
    }
  }

  onBeforeUnload(event) {
    if (!window.hasUnsavedChanges) return;
    event.preventDefault();
    event.returnValue =
      "You have unsaved changes. Are you sure you want to leave this page?";
  }

  onClick(event) {
    const button = event.target.closest('[data-behaviour="form_submit"]');
    if (!button) return;
    event.preventDefault();
    if (button.hasAttribute("aria-disabled")) return;
    const form = button.closest("form");
    if (!form) return;
    const commitAction = button.dataset.commitAction;
    const commitField = form.querySelector("#commit_action_field");
    if (commitAction && commitField) commitField.value = commitAction;
    if (commitAction && !commitField) {
      const input = document.createElement("input");
      input.type = "hidden";
      input.name = "commit_action";
      input.value = commitAction;
      form.appendChild(input);
    }
    form
      .querySelectorAll(".menu-toggle-split")
      .forEach((el) => el.classList.add("visually-hidden"));
    if (validateForm(form).length) {
      form
        .querySelectorAll(".menu-toggle-split")
        .forEach((el) => el.classList.remove("visually-hidden"));
      return;
    }
    this.setConvertedTimes(form);
    if (commitAction === "save_and_continue") {
      this.saveAndContinue(form);
      return;
    }
    this.submitForm(form);
  }

  async submitForm(form) {
    if (
      form.querySelector("lexxy-editor") &&
      !customElements.get("lexxy-editor")
    ) {
      if (form.dataset.lexxySubmitDeferred) return;
      form.dataset.lexxySubmitDeferred = "true";
      await customElements.whenDefined("lexxy-editor");
      delete form.dataset.lexxySubmitDeferred;
    }
    // Turbo only intercepts real submit events; form.submit() fires none
    // and would skip the progressive-form data sync in onSubmit.
    const submitEvent = new Event("submit", {
      bubbles: true,
      cancelable: true,
    });
    if (form.dispatchEvent(submitEvent)) {
      HTMLFormElement.prototype.submit.call(form);
    }
    window.hasUnsavedChanges = false;
    this.hideDropdown();
    this.showLoading(form);
  }

  setConvertedTimes(form) {
    form.querySelectorAll('[data-converted-time="true"]').forEach((field) => {
      if (field.dataset.utcValue) field.value = field.dataset.utcValue;
    });
  }

  async saveAndContinue(form) {
    this.showLoading(form);
    const editors = [...form.querySelectorAll("lexxy-editor")].filter(
      filterActiveLexxyEditor,
    );
    if (editors.length) await customElements.whenDefined("lexxy-editor");
    const body = new FormData(form);
    editors.forEach((editor) => {
      if (editor.name && editor.value) body.append(editor.name, editor.value);
      if (editor.id)
        form
          .querySelectorAll(`input[name^="${editor.id}_attachments_"]`)
          .forEach((input) => body.append(input.name, input.value));
    });
    const isMultipart =
      form.enctype === "multipart/form-data" || editors.length > 0;
    const options = {
      method: form.method || "post",
      headers: {
        Accept: "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
          ?.content,
      },
    };
    if (isMultipart) {
      options.body = body;
    } else {
      options.body = new URLSearchParams(body);
      options.headers["Content-Type"] = "application/x-www-form-urlencoded";
    }
    try {
      const response = await fetch(form.action, options);
      const data = await response.json();
      if (!response.ok) throw data;
      this.resetButtons(form);
      toastMessage(data.message || "Form was successfully saved", "success");
      if (data.data)
        Object.entries(data.data).forEach(([key, value]) => {
          const field = form.querySelector(`[name="${key}"]`);
          if (field) field.value = value;
        });
      if (data.reload_url) await this.reloadNestedFields(data.reload_url);
      window.hasUnsavedChanges = false;
    } catch (error) {
      this.resetButtons(form);
      toastMessage(error?.message || "Error saving form", "error");
      window.scrollTo({ top: 0, behavior: "smooth" });
    }
    this.hideDropdown();
  }

  async reloadNestedFields(url) {
    try {
      const response = await fetch(url);
      if (!response.ok)
        throw new Error(`Form reload failed: ${response.status}`);
      const content = new DOMParser().parseFromString(
        await response.text(),
        "text/html",
      );
      const scrollY = window.scrollY;
      document.querySelectorAll(".nested-field-wrapper").forEach((wrapper) => {
        const replacement = content.querySelector(
          `[data-table-name="${wrapper.dataset.tableName}"]`,
        );
        if (!replacement) return;
        const destroyedRecords = [...wrapper.querySelectorAll(".destroy-field")]
          .filter((field) => field.value === "1")
          .map(
            (field) =>
              field
                .closest(".nested-fields")
                ?.querySelector('input[name*="[id]"]')?.value,
          )
          .filter(Boolean);
        wrapper.replaceWith(replacement);
        destroyedRecords.forEach((recordId) => {
          replacement
            .querySelectorAll('input[name*="[id]"]')
            .forEach((field) => {
              if (field.value !== recordId) return;
              const nestedField = field.closest(".nested-fields");
              nestedField.querySelector(".destroy-field").value = "1";
              nestedField.hidden = true;
            });
        });
      });
      window.scrollTo(0, scrollY);
    } catch (error) {
      console.error("Error reloading form:", error);
      toastMessage(
        "Error reloading form content. Please refresh the page.",
        "error",
      );
    }
  }

  showLoading(form) {
    const scope = form || document;
    scope.querySelectorAll('[data-behaviour="form_submit"]').forEach((el) => {
      el.setAttribute("aria-busy", "true");
      el.setAttribute("aria-disabled", "true");
    });
  }

  resetButtons(form) {
    const scope = form || document;
    scope.querySelectorAll('[data-behaviour="form_submit"]').forEach((el) => {
      el.removeAttribute("aria-busy");
      el.removeAttribute("aria-disabled");
      el.disabled = false;
    });
    scope
      .querySelectorAll(".menu-toggle-split, input[type='submit']")
      .forEach((el) => {
        el.classList.remove("visually-hidden");
        el.disabled = false;
      });
  }

  hideDropdown() {
    document
      .querySelectorAll(
        ".menu-toggle-split.show, .menu.table-action-dropdown.show",
      )
      .forEach((el) => el.classList.remove("show"));
  }
}
