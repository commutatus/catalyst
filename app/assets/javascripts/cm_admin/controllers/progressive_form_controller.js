import { Controller } from "@hotwired/stimulus";

const AUTOSAVE_INACTIVITY_MS = 10000;

export default class extends Controller {
  static values = {
    modelName: String,
    actionName: String,
    recordId: String,
  };

  connect() {
    this.dirty = false;
    this.discarding = false;
    this.pendingSaves = new Set();
    this.saveTimer = null;
    this.element.addEventListener("input", this.markDirty);
    this.element.addEventListener("change", this.markDirty);
    this.element.addEventListener("cm:progressive:discard", this.handleDiscard);
    this.element.addEventListener("cm:progressive:save-now", this.saveNow);
    document.addEventListener("turbo:before-visit", this.saveOnLeave);
  }

  disconnect() {
    this.element.removeEventListener("input", this.markDirty);
    this.element.removeEventListener("change", this.markDirty);
    this.element.removeEventListener("cm:progressive:discard", this.handleDiscard);
    this.element.removeEventListener("cm:progressive:save-now", this.saveNow);
    document.removeEventListener("turbo:before-visit", this.saveOnLeave);
    if (this.saveTimer) clearTimeout(this.saveTimer);
  }

  markDirty = () => {
    if (this.discarding) return;
    this.dirty = true;
    if (this.saveTimer) clearTimeout(this.saveTimer);
    this.saveTimer = setTimeout(() => this.save(), AUTOSAVE_INACTIVITY_MS);
  };

  saveNow = () => {
    if (this.discarding) return;
    this.save();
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
    this.element.dispatchEvent(
      new CustomEvent("cm:progressive:autosave-idle", { bubbles: true }),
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
    const step = this.element.querySelector('input[name="step"]')?.value || "0";
    const passwordNames = new Set(
      [...this.element.querySelectorAll('input[type="password"]')]
        .map((el) => el.name)
        .filter(Boolean),
    );
    const body = new URLSearchParams();
    new FormData(this.element).forEach((value, key) => {
      if (typeof value !== "string" || passwordNames.has(key)) return;
      if (key === "_method") return;
      body.append(key, value);
    });
    body.set("step", step);
    body.set("model_name", this.modelNameValue);
    body.set("action_name", this.actionNameValue);
    body.set("record_id", this.recordIdValue || "");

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
          this.element.dispatchEvent(
            new CustomEvent("cm:progressive:saved", {
              bubbles: true,
              detail: { savedAt: Date.now() },
            }),
          );
        }
      })
      .finally(() => {
        this.pendingSaves.delete(request);
        if (this.pendingSaves.size === 0) this.notifyIdle();
      });
  }
}
