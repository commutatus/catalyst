import { Controller } from "@hotwired/stimulus";

import { markFormSaved } from "catalyst/controllers/unsaved_changes_controller";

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
  const element = form?.jquery ? form[0] : form;
  if (!element) return;
  element.querySelectorAll('input[type="tel"]').forEach((input) => {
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

export function validateForm(form) {
  const element = form?.jquery ? form[0] : form;
  if (!element) return [];
  const errors = [];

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
    });

  element.querySelectorAll(".combobox-toggle.required").forEach((field) => {
    if (inDestroyedNestedField(field) || field.closest(".hidden")) return;
    field.classList.toggle("is-invalid", !field.value);
    if (field.value) return;
    errors.push(field);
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
    this.onSubmit = this.onSubmit.bind(this);
    document.addEventListener("click", this.onClick);
    document.addEventListener("submit", this.onSubmit, true);
    document.addEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    this.onPageShow = () => this.resetButtons();
    window.addEventListener("pageshow", this.onPageShow);
  }

  disconnect() {
    if (window.ctFormValidationController !== this) return;
    window.ctFormValidationController = null;
    document.removeEventListener("click", this.onClick);
    document.removeEventListener("submit", this.onSubmit, true);
    document.removeEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    window.removeEventListener("pageshow", this.onPageShow);
  }

  onSubmit(event) {
    if (!event.target.matches?.("[data-ct-progressive-form]")) return;

    syncTelInputsToE164(event.target);
    this.setConvertedTimes(event.target);
  }

  onClick(event) {
    const button = event.target.closest('[data-behaviour="form_submit"]');
    if (!button) return;
    event.preventDefault();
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
    if (form.dataset.isDrawerForm !== "true") {
      form.dispatchEvent(new CustomEvent("unsaved-changes:submission-start"));
    }
    // Trigger jQuery submit handlers first; native form.submit() skips them.
    if (window.jQuery) {
      const event = window.jQuery.Event("submit");
      window.jQuery(form).trigger(event);
      if (typeof form.submit !== "function" && !event.isDefaultPrevented()) {
        HTMLFormElement.prototype.submit.call(form);
      }
    } else {
      HTMLFormElement.prototype.submit.call(form);
    }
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
      markFormSaved(form);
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
    scope
      .querySelectorAll('[data-behaviour="form_submit_spinner"]')
      .forEach((el) => el.classList.remove("visually-hidden"));
    scope.querySelectorAll('[data-behaviour="form_submit"]').forEach((el) => {
      el.classList.add("visually-hidden");
      el.disabled = true;
    });
  }

  resetButtons(form) {
    const scope = form || document;
    scope
      .querySelectorAll('[data-behaviour="form_submit_spinner"]')
      .forEach((el) => el.classList.add("visually-hidden"));
    scope.querySelectorAll('[data-behaviour="form_submit"]').forEach((el) => {
      el.classList.remove("visually-hidden");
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
