import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

const SAVED_FLASH_MS = 1800;
const TOAST_DELAY_MS = 6000;
const TOGGLE_MENU_CLOSE_MS = 350;

export default class extends Controller {
  static targets = [
    "trigger",
    "value",
    "status",
    "editor",
    "input",
    "hint",
    "invalid",
    "switch",
    "switchState",
    "error",
    "errorMessage",
  ];

  static values = {
    url: String,
    field: String,
    model: String,
    param: String,
    type: String,
    label: String,
  };

  connect() {
    this.idleIcon = this.statusTarget.firstElementChild?.cloneNode(true);
    this.savedValue = this.currentValue();
  }

  disconnect() {
    clearTimeout(this.savedTimer);
  }

  open(event) {
    event.preventDefault();
    if (this.saving) return;

    this.clearError();
    this.inputTarget.value = this.savedValue ?? "";
    this.showInvalid(null);
    this.triggerTarget.hidden = true;
    this.editorTarget.hidden = false;
    this.element.classList.add("is-editing");
    this.inputTarget.focus();
    this.inputTarget.select();
  }

  keydown(event) {
    if (event.key === "Enter") {
      event.preventDefault();
      this.commit();
      this.triggerTarget.focus();
    } else if (event.key === "Escape") {
      event.preventDefault();
      this.closeEditor();
      this.triggerTarget.focus();
    }
  }

  save(event) {
    event.preventDefault();
    this.commit();
  }

  cancel(event) {
    event.preventDefault();
    this.closeEditor();
    this.triggerTarget.focus();
  }

  commit() {
    if (this.editorTarget.hidden) return;

    const draft = this.inputTarget.value;
    if (draft === (this.savedValue ?? "")) {
      this.closeEditor();
      return;
    }

    this.closeEditor();
    this.persist(draft, { optimistic: () => this.showText(draft) });
  }

  pick({ params }) {
    const value = String(params.value);
    if (value === this.savedValue) return;

    const option = this.optionFor(value);
    this.persist(value, {
      optimistic: () => this.showOption(option),
      toast: `${this.labelValue} changed to ${option?.textContent.trim() || value}`,
    });
  }

  toggle() {
    const checked = this.switchTarget.checked;
    this.persist(checked, {
      optimistic: () => this.showBoolean(checked),
      toast: `${this.labelValue} set to ${checked ? "Yes" : "No"}`,
    });
    setTimeout(
      () => bootstrap.Menu.getInstance(this.triggerTarget)?.hide(),
      TOGGLE_MENU_CLOSE_MS,
    );
  }

  retry() {
    if (this.lastAttempt) this.persist(...this.lastAttempt);
  }

  async persist(value, options = {}) {
    const previous = this.savedValue;
    const previousDisplay = this.valueTarget.cloneNode(true).childNodes;
    this.lastAttempt = [value, options];

    this.clearError();
    options.optimistic?.();
    this.setState("saving");

    try {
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

      if (!response.ok || response.redirected) {
        this.restore(previous, previousDisplay);
        this.fail(response.status, data.message, value);
        return;
      }

      this.savedValue = this.normalize(value);
      this.renderDisplay(data.display);
      this.syncEditors();
      this.setState("saved");
      if (options.toast && !options.quiet) {
        this.showUndoToast(options.toast, previous);
      }
    } catch {
      this.restore(previous, previousDisplay);
      this.fail(0, null, value);
    }
  }

  fail(status, message, attempted) {
    if (status === 422 && this.typeValue === "input" && message) {
      this.setState(null);
      this.reopenWithError(String(attempted), message);
      return;
    }

    this.setState("error");
    this.errorMessageTarget.textContent =
      status === 422 && message
        ? `${message}. Change reverted.`
        : "Couldn't save — change reverted.";
    this.errorTarget.hidden = false;
  }

  reopenWithError(draft, message) {
    this.triggerTarget.hidden = true;
    this.editorTarget.hidden = false;
    this.element.classList.add("is-editing");
    this.inputTarget.value = draft;
    this.showInvalid(message);
    this.inputTarget.focus();
  }

  showInvalid(message) {
    const invalid = Boolean(message);
    this.invalidTarget.textContent = message || "";
    this.invalidTarget.hidden = !invalid;
    this.hintTarget.hidden = invalid;
    this.inputTarget.classList.toggle("is-invalid", invalid);
    this.inputTarget.setAttribute("aria-invalid", String(invalid));
  }

  closeEditor() {
    if (!this.hasEditorTarget) return;

    this.editorTarget.hidden = true;
    this.triggerTarget.hidden = false;
    this.element.classList.remove("is-editing");
  }

  setState(state) {
    clearTimeout(this.savedTimer);
    this.saving = state === "saving";
    this.element.classList.toggle("is-saving", state === "saving");
    this.element.classList.toggle("is-saved", state === "saved");
    this.element.classList.toggle("has-error", state === "error");
    this.triggerTarget.setAttribute("aria-busy", String(this.saving));
    this.statusTarget.replaceChildren(this.statusIcon(state));

    if (state === "saved") {
      this.savedTimer = setTimeout(() => this.setState(null), SAVED_FLASH_MS);
    }
  }

  statusIcon(state) {
    if (state === "saving") {
      const spinner = document.createElement("span");
      spinner.className = "spinner-border spinner-sm";
      spinner.setAttribute("role", "status");
      spinner.setAttribute("aria-label", "Saving");
      return spinner;
    }
    if (state === "saved" || state === "error") {
      const icon = document.createElement("i");
      icon.className =
        state === "saved"
          ? "fa-solid fa-check inline-edit__saved"
          : "fa-solid fa-circle-exclamation inline-edit__failed";
      icon.setAttribute("aria-hidden", "true");
      return icon;
    }
    return this.idleIcon?.cloneNode(true) ?? "";
  }

  clearError() {
    this.errorTarget.hidden = true;
    this.element.classList.remove("has-error");
  }

  restore(previous, previousDisplay) {
    this.savedValue = previous;
    this.valueTarget.replaceChildren(...previousDisplay);
    this.syncEditors();
  }

  renderDisplay(display) {
    if (display == null) return;

    const template = document.createElement("template");
    // eslint-disable-next-line no-unsanitized/property -- display is rendered and HTML-escaped by the server's update action
    template.innerHTML = display;
    this.valueTarget.replaceChildren(template.content);
  }

  syncEditors() {
    if (this.typeValue === "toggle") {
      const on = this.savedValue === true;
      this.switchTarget.checked = on;
      this.switchStateTarget.textContent = on ? "Yes" : "No";
    } else if (this.typeValue === "dropdown") {
      this.element.querySelectorAll('[role="option"]').forEach((option) => {
        const selected =
          option.dataset.inlineEditValueParam === this.savedValue;
        option.classList.toggle("selected", selected);
        option.setAttribute("aria-selected", String(selected));
      });
    }
  }

  showText(text) {
    this.valueTarget.textContent = text;
  }

  showOption(option) {
    const content = option?.querySelector(".menu-item-content");
    if (content) {
      this.valueTarget.replaceChildren(...content.cloneNode(true).childNodes);
    }
  }

  showBoolean(checked) {
    this.valueTarget.textContent = checked ? "Yes" : "No";
    this.switchStateTarget.textContent = checked ? "Yes" : "No";
  }

  optionFor(value) {
    return [...this.element.querySelectorAll('[role="option"]')].find(
      (option) => option.dataset.inlineEditValueParam === value,
    );
  }

  currentValue() {
    if (this.typeValue === "toggle") return this.switchTarget.checked;
    if (this.typeValue === "dropdown") {
      return (
        this.element.querySelector('[role="option"].selected')?.dataset
          .inlineEditValueParam ?? null
      );
    }
    return this.inputTarget.value;
  }

  normalize(value) {
    return typeof value === "boolean" ? value : String(value);
  }

  showUndoToast(message, previous) {
    const container = document.querySelector(
      '[data-behaviour="flash-container"]',
    );
    if (!container) return;

    const wrapper = document.createElement("div");
    wrapper.className = "ct-toast-container";
    const toast = document.createElement("div");
    toast.className = "toast inline-edit__toast";
    toast.setAttribute("role", "status");
    toast.setAttribute("aria-live", "polite");

    const body = document.createElement("div");
    body.className = "toast-body inline-edit__toast-body";
    const icon = document.createElement("i");
    icon.className = "fa-solid fa-circle-check inline-edit__toast-icon";
    icon.setAttribute("aria-hidden", "true");
    const text = document.createElement("span");
    text.className = "inline-edit__toast-message";
    text.textContent = message;
    const undo = document.createElement("button");
    undo.type = "button";
    undo.className = "btn btn-link inline-edit__undo";
    const undoIcon = document.createElement("i");
    undoIcon.className = "fa-solid fa-rotate-left";
    undoIcon.setAttribute("aria-hidden", "true");
    undo.append(undoIcon, "Undo");
    const close = document.createElement("button");
    close.type = "button";
    close.className = "inline-edit__toast-close";
    close.dataset.bsDismiss = "toast";
    close.setAttribute("aria-label", "Dismiss");
    const closeIcon = document.createElement("i");
    closeIcon.className = "fa-solid fa-xmark";
    closeIcon.setAttribute("aria-hidden", "true");
    close.append(closeIcon);
    body.append(icon, text, undo, close);
    toast.append(body);
    wrapper.append(toast);
    container.replaceChildren(wrapper);

    const instance = bootstrap.Toast.getOrCreateInstance(toast, {
      autohide: true,
      delay: TOAST_DELAY_MS,
    });
    undo.addEventListener(
      "click",
      () => {
        instance.hide();
        this.undo(previous);
      },
      { once: true },
    );
    instance.show();
  }

  undo(previous) {
    if (this.typeValue === "toggle") {
      this.switchTarget.checked = previous;
      this.persist(previous, {
        optimistic: () => this.showBoolean(previous),
        quiet: true,
      });
    } else {
      this.persist(previous, {
        optimistic: () => this.showOption(this.optionFor(previous)),
        quiet: true,
      });
    }
  }

  csrfToken() {
    return document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");
  }
}
