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
      // Flatpickr and file inputs are hidden inputs whose visible UI is a
      // sibling, so they only need to be outside `.hidden` containers. The
      // input itself carries `.hidden`, so only hidden ancestors count here.
      if (
        field.classList.contains("flatpickr-input") ||
        field.type === "file"
      ) {
        if (field.parentElement?.closest(".hidden")) return;
      } else if (field.getClientRects().length === 0) {
        return;
      }
      field.classList.remove("is-invalid");
      const flatpickrVisibleInput =
        field.classList.contains("flatpickr-input") &&
        field.nextElementSibling?.matches("input")
          ? field.nextElementSibling
          : null;
      flatpickrVisibleInput?.classList.remove("is-invalid");
      const uploadWrapper =
        field.type === "file"
          ? field.closest('[data-field-type$="file_upload"]')
          : null;
      const fileLabel = uploadWrapper?.querySelector(".cm-file-upload-label");
      fileLabel?.classList.remove("is-invalid");
      let empty = !field.value.trim();
      if (empty && uploadWrapper) {
        empty = !uploadWrapper.querySelector(
          '[data-section="destroy-attachment"]:not(.hidden)',
        );
      }
      if (!empty) return;
      field.classList.add("is-invalid");
      flatpickrVisibleInput?.classList.add("is-invalid");
      if (fileLabel) {
        fileLabel.classList.add("is-invalid");
        errors.push(fileLabel);
      } else if (flatpickrVisibleInput) {
        errors.push(flatpickrVisibleInput);
      } else {
        errors.push(field);
      }
    });

  element.querySelectorAll("select.required").forEach((field) => {
    if (inDestroyedNestedField(field) || field.closest(".hidden")) return;
    field.classList.remove("is-invalid");
    field.parentElement
      .querySelector(".ts-control")
      ?.classList.remove("is-invalid");
    const value = Array.isArray(field.value) ? field.value : field.value.trim();
    if (value.length) return;
    const tsControl = field.parentElement.querySelector(".ts-control");
    tsControl?.classList.add("is-invalid");
    field.classList.add("is-invalid");
    errors.push(tsControl || field);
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
    if (window.cmFormValidationController) return;
    window.cmFormValidationController = this;
    this.onClick = this.onClick.bind(this);
    this.onTurboSubmitEnd = () => this.resetButtons();
    this.onTurboRender = () =>
      requestAnimationFrame(() => this.reinitializeWidgets());
    document.addEventListener("click", this.onClick);
    document.addEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    document.addEventListener("turbo:render", this.onTurboRender);
    this.onPageShow = this.resetButtons.bind(this);
    window.addEventListener("pageshow", this.onPageShow);

    this.onFormInput = this.onFormInput.bind(this);
    this.onBeforeVisit = this.onBeforeVisit.bind(this);
    this.refreshLeaveGuard = this.refreshLeaveGuard.bind(this);
    this.onSubmit = this.onSubmit.bind(this);
    document.addEventListener("input", this.onFormInput);
    document.addEventListener("submit", this.onSubmit, true);
    document.addEventListener("turbo:before-visit", this.onBeforeVisit);
    document.addEventListener("turbo:render", this.refreshLeaveGuard);
    this.refreshLeaveGuard();
  }

  disconnect() {
    if (window.cmFormValidationController !== this) return;
    window.cmFormValidationController = null;
    document.removeEventListener("click", this.onClick);
    document.removeEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    document.removeEventListener("turbo:render", this.onTurboRender);
    window.removeEventListener("pageshow", this.onPageShow);
    document.removeEventListener("input", this.onFormInput);
    document.removeEventListener("submit", this.onSubmit, true);
    document.removeEventListener("turbo:before-visit", this.onBeforeVisit);
    document.removeEventListener("turbo:render", this.refreshLeaveGuard);
    if (this.leaveGuardSet) {
      window.onbeforeunload = null;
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
      window.onbeforeunload = (e) => {
        if (!window.hasUnsavedChanges) return;
        const message =
          "You have unsaved changes. Are you sure you want to leave this page?";
        e.returnValue = message;
        return message;
      };
      this.leaveGuardSet = true;
    } else if (!shouldGuard && this.leaveGuardSet) {
      window.onbeforeunload = null;
      this.leaveGuardSet = false;
    }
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
    this.lockSubmitButtonWidth();
    if (commitAction && !commitField) {
      const input = document.createElement("input");
      input.type = "hidden";
      input.name = "commit_action";
      input.value = commitAction;
      form.appendChild(input);
    }
    document
      .querySelectorAll(".menu-toggle-split")
      .forEach((el) => el.classList.add("visually-hidden"));
    if (validateForm(form).length) {
      document
        .querySelectorAll(".menu-toggle-split")
        .forEach((el) => el.classList.remove("visually-hidden"));
      return;
    }
    this.setConvertedTimes(form);
    if (commitAction === "save_and_continue") {
      this.saveAndContinue(form);
      return;
    }
    HTMLFormElement.prototype.submit.call(form);
    window.hasUnsavedChanges = false;
    this.hideDropdown();
    if (form.dataset.isDrawerForm !== "true") this.showLoading();
  }

  setConvertedTimes(form) {
    form.querySelectorAll('[data-converted-time="true"]').forEach((field) => {
      if (field.dataset.utcValue) field.value = field.dataset.utcValue;
    });
  }

  async saveAndContinue(form) {
    this.showLoading();
    const editors = [...form.querySelectorAll("lexxy-editor")].filter(
      filterActiveLexxyEditor,
    );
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
      headers: { Accept: "application/json" },
    };
    if (isMultipart) {
      options.body = body;
    } else {
      options.body = new URLSearchParams(body);
      options.headers["Content-Type"] = "application/x-www-form-urlencoded";
    }
    try {
      const response = await fetch(`${form.action}.json`, options);
      const data = await response.json();
      if (!response.ok) throw data;
      this.resetButtons();
      toastMessage(data.message || "Form was successfully saved", "success");
      if (data.data)
        Object.entries(data.data).forEach(([key, value]) => {
          const field = form.querySelector(`[name="${key}"]`);
          if (field) field.value = value;
        });
      if (data.reload_url) await this.reloadNestedFields(data.reload_url);
      window.hasUnsavedChanges = false;
    } catch (error) {
      this.resetButtons();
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
      this.application.load();
      this.element
        .querySelectorAll('select.tom-select, select[data-controller="select"]')
        .forEach((select) => window.cmSelect?.(select));
    } catch (error) {
      console.error("Error reloading form:", error);
      toastMessage(
        "Error reloading form content. Please refresh the page.",
        "error",
      );
    }
  }

  reinitializeWidgets() {
    document
      .querySelectorAll('select.tom-select[data-controller~="select"]')
      .forEach((select) => {
        if (!select.tomselect) window.cmSelect?.(select);
      });

    document
      .querySelectorAll('[data-controller~="flatpickr"]')
      .forEach((wrapper) => {
        const input = wrapper.querySelector('[data-flatpickr-target="input"]');
        if (input?._flatpickr) return;
        this.application
          .getControllerForElementAndIdentifier(wrapper, "flatpickr")
          ?.connect();
      });
  }

  // The "Submitting..." button replaces the submit button group: give it the group's width so
  // the buttons after it (Discard) don't move. Measured before the menu toggle is hidden.
  lockSubmitButtonWidth() {
    document
      .querySelectorAll('[data-behaviour="form_submit_spinner"]')
      .forEach((spinner) => {
        const group = spinner.parentElement?.querySelector(
          ":scope > .btn-group",
        );
        const width = group?.getBoundingClientRect().width;
        if (width) spinner.style.width = `${width}px`;
      });
  }

  showLoading() {
    document
      .querySelectorAll('[data-behaviour="form_submit_spinner"]')
      .forEach((el) => el.classList.remove("visually-hidden"));
    document
      .querySelectorAll('[data-behaviour="form_submit"]')
      .forEach((el) => el.classList.add("visually-hidden"));
    // Hide the emptied group too, or it keeps its flex gap and pushes the buttons along.
    document
      .querySelectorAll(".form-submit-button-container > .btn-group")
      .forEach((el) => el.classList.add("visually-hidden"));
  }

  resetButtons() {
    document
      .querySelectorAll(".form-submit-button-container > .btn-group")
      .forEach((el) => el.classList.remove("visually-hidden"));
    document
      .querySelectorAll('[data-behaviour="form_submit_spinner"]')
      .forEach((el) => el.classList.add("visually-hidden"));
    document
      .querySelectorAll('[data-behaviour="form_submit"]')
      .forEach((el) => el.classList.remove("visually-hidden"));
    document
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
