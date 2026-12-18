import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

const SAVED_FLASH_MS = 1800;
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
    "retry",
  ];

  static values = {
    url: String,
    field: String,
    model: String,
    action: String,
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
    this.rejectedDraft = null;
    this.inputTarget.value = this.savedValue ?? "";
    this.showInvalid(null);
    this.triggerTarget.hidden = true;
    this.editorTarget.hidden = false;
    this.element.classList.add("is-editing");
    this.inputTarget.focus();
    this.inputTarget.select();
  }

  keydown(event) {
    if (event.key === "Enter" && event.target === this.inputTarget) {
      event.preventDefault();
      this.commit();
      if (this.editorTarget.hidden) this.triggerTarget.focus();
    } else if (event.key === "Escape") {
      event.preventDefault();
      this.closeEditor();
      this.triggerTarget.focus();
    }
  }

  keepFocus(event) {
    event.preventDefault();
  }

  save() {
    this.commit();
    if (this.editorTarget.hidden) this.triggerTarget.focus();
  }

  cancel() {
    this.closeEditor();
    this.triggerTarget.focus();
  }

  focusout(event) {
    if (this.editorTarget.contains(event.relatedTarget)) return;

    this.commit({ leaving: true });
  }

  commit({ leaving = false } = {}) {
    if (this.editorTarget.hidden) return;

    const draft = this.inputTarget.value;
    if (draft === (this.savedValue ?? "")) {
      this.closeEditor();
      return;
    }
    if (draft === this.rejectedDraft) {
      if (leaving) this.closeEditor();
      return;
    }

    this.closeEditor();
    this.persist(draft, { optimistic: () => this.showText(draft) });
  }

  pick(event) {
    const { value } = event.currentTarget.dataset;
    if (this.saving || value === this.savedValue) return;

    const option = this.optionFor(value);
    this.persist(value, {
      optimistic: () => this.showOption(option),
      toast: `${this.labelValue} changed to ${option?.textContent.trim() || value}`,
    });
  }

  toggle() {
    if (this.saving) {
      this.switchTarget.checked = this.savedValue;
      return;
    }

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
          inline_action: this.actionValue,
        }),
      });
      const data = await response.json().catch(() => ({}));

      if (!response.ok || response.redirected) {
        this.restore(previous, previousDisplay);
        this.fail(response.status, data.message, value);
        return;
      }

      this.savedValue = this.normalize("value" in data ? data.value : value);
      this.rejectedDraft = null;
      this.renderDisplay(data.display);
      this.syncEditors();
      this.setState("saved");
      if (options.toast) window.toastMessage(options.toast);
    } catch {
      this.restore(previous, previousDisplay);
      this.fail(0, null, value);
    }
  }

  fail(status, message, attempted) {
    const rejected = [403, 422].includes(status) && Boolean(message);
    if (status === 422 && rejected && this.typeValue === "input") {
      this.setState(null);
      this.rejectedDraft = String(attempted);
      this.reopenWithError(this.rejectedDraft, message);
      return;
    }

    this.setState("error");
    this.errorMessageTarget.textContent = rejected
      ? `${message}. Change reverted.`
      : "Couldn't save — change reverted.";
    this.retryTarget.hidden = !(status === 0 || status >= 500);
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
    if (this.element.classList.contains("has-error")) this.setState(null);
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
        const selected = option.dataset.value === this.savedValue;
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
      (option) => option.dataset.value === value,
    );
  }

  currentValue() {
    if (this.typeValue === "toggle") return this.switchTarget.checked;
    if (this.typeValue === "dropdown") {
      return (
        this.element.querySelector('[role="option"].selected')?.dataset.value ??
        null
      );
    }
    return this.inputTarget.value;
  }

  normalize(value) {
    if (this.typeValue === "toggle") return Boolean(value);
    return value == null ? "" : String(value);
  }

  csrfToken() {
    return document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");
  }
}
