import { Controller } from "@hotwired/stimulus";

const SAVE_STATE_TICK_MS = 30000;

export default class extends Controller {
  static targets = ["saveState"];

  connect() {
    this.lastSavedAt = this.initialSavedAt();
    this.render();
    this.stateInterval = setInterval(
      () => this.render(),
      SAVE_STATE_TICK_MS,
    );
    document.addEventListener("cm:progressive:saved", this.onSaved);
  }

  disconnect() {
    clearInterval(this.stateInterval);
    document.removeEventListener("cm:progressive:saved", this.onSaved);
  }

  saveNow() {
    const form = document.querySelector(
      ".form-page form[data-controller*='progressive-form']",
    );
    form?.dispatchEvent(
      new CustomEvent("cm:progressive:save-now", { bubbles: true }),
    );
  }

  onSaved = (event) => {
    this.lastSavedAt = event.detail?.savedAt ?? Date.now();
    this.render();
  };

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
