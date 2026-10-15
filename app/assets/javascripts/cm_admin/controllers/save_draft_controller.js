import { Controller } from "@hotwired/stimulus";

const AUTOSAVE_INACTIVITY_MS = 10000;
const SAVE_STATE_TICK_MS = 30000;
const EVENT_INPUT = "input";
const EVENT_CHANGE = "change";
const EVENT_DISCARD = "cm:form:discard";
const EVENT_BEFORE_VISIT = "turbo:before-visit";

// Owns all draft persistence for a form page: inactivity autosave, manual
// Save Draft, save-on-navigate, the discard handshake and the
// "Autosaved X ago" indicator. Attached to .form-page; the managed form is
// marked with data-autosave-form so drawer/modal forms stay untouched.
export default class extends Controller {
  static targets = ["saveState"];

  connect() {
    this.dirty = false;
    this.discarding = false;
    this.pendingSaves = new Set();
    this.saveTimer = null;
    this.formEl = this.element.querySelector("form[data-autosave-form]");
    this.lastSavedAt = this.initialSavedAt();
    this.render();
    this.stateInterval = setInterval(() => this.render(), SAVE_STATE_TICK_MS);
    if (this.formEl) {
      this.formEl.addEventListener(EVENT_INPUT, this.markDirty);
      this.formEl.addEventListener(EVENT_CHANGE, this.markDirty);
      this.formEl.addEventListener(EVENT_DISCARD, this.handleDiscard);
      document.addEventListener(EVENT_BEFORE_VISIT, this.saveOnLeave);
    }
  }

  disconnect() {
    if (this.formEl) {
      this.formEl.removeEventListener(EVENT_INPUT, this.markDirty);
      this.formEl.removeEventListener(EVENT_CHANGE, this.markDirty);
      this.formEl.removeEventListener(EVENT_DISCARD, this.handleDiscard);
      document.removeEventListener(EVENT_BEFORE_VISIT, this.saveOnLeave);
    }
    if (this.saveTimer) clearTimeout(this.saveTimer);
    clearInterval(this.stateInterval);
  }

  saveNow() {
    if (this.discarding) return;
    this.save();
  }

  markDirty = () => {
    if (this.discarding) return;
    this.dirty = true;
    if (this.saveTimer) clearTimeout(this.saveTimer);
    this.saveTimer = setTimeout(() => this.save(), AUTOSAVE_INACTIVITY_MS);
  };

  handleDiscard = () => {
    this.discarding = true;
    this.dirty = false;
    if (this.saveTimer) clearTimeout(this.saveTimer);
    if (this.pendingSaves.size === 0) {
      this.notifyIdle();
    }
  };

  saveOnLeave = () => {
    if (!this.dirty || this.discarding) return;
    this.dirty = false;
    this.sendSave({ keepalive: true });
  };

  notifyIdle() {
    this.formEl.dispatchEvent(
      new CustomEvent("cm:form:autosave-idle", { bubbles: true }),
    );
  }

  save() {
    if (this.discarding) return;
    this.dirty = false;
    if (this.saveTimer) {
      clearTimeout(this.saveTimer);
      this.saveTimer = null;
    }
    this.sendSave();
  }

  sendSave(options = {}) {
    const step =
      this.formEl.querySelector('input[name="step"]')?.value || "0";
    const passwordNames = new Set(
      [...this.formEl.querySelectorAll('input[type="password"]')]
        .map((el) => el.name)
        .filter(Boolean),
    );
    const body = new URLSearchParams();
    new FormData(this.formEl).forEach((value, key) => {
      if (typeof value !== "string" || passwordNames.has(key)) return;
      if (key === "_method") return;
      body.append(key, value);
    });
    body.set("step", step);
    body.set("model_name", this.formEl.dataset.autosaveModelName || "");
    body.set("action_name", this.formEl.dataset.autosaveActionName || "");
    body.set("record_id", this.formEl.dataset.autosaveRecordId || "");

    const csrfToken = document
      .querySelector('meta[name="csrf-token"]')
      ?.getAttribute("content");

    const request = fetch("/cm_admin/cm_api/save_progressive_form", {
      method: "POST",
      keepalive: Boolean(options.keepalive),
      headers: {
        "X-CSRF-Token": csrfToken,
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body,
    }).catch(() => {});

    this.pendingSaves.add(request);
    request
      .then((response) => {
        if (response.ok) {
          this.lastSavedAt = Date.now();
          this.render();
        }
      })
      .finally(() => {
        this.pendingSaves.delete(request);
        if (this.pendingSaves.size === 0) this.notifyIdle();
      });
  }

  initialSavedAt() {
    const target = this.saveStateTargets[0];
    const raw = target?.dataset.cmFormSavedAt;
    return raw ? Number(raw) * 1000 : null;
  }

  render() {
    const target = this.saveStateTargets[0];
    if (!target || !this.lastSavedAt) return;
    target.textContent = `Autosaved ${this.relativeTime(this.lastSavedAt)}`;
  }

  relativeTime(timestampMs) {
    const seconds = Math.floor((Date.now() - timestampMs) / 1000);
    if (seconds < 60) return "just now";
    if (seconds < 3600) return `${Math.floor(seconds / 60)} min ago`;
    if (seconds < 86400) return `${Math.floor(seconds / 3600)} hr ago`;
    return `${Math.floor(seconds / 86400)} days ago`;
  }
}
