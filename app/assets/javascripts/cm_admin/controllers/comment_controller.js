import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["submit"];

  connect() {
    this.hasChanges = false;
    this.uploadCount = 0;

    this.handleBeforeVisit = this.handleBeforeVisit.bind(this);

    this.element.addEventListener("lexxy:change", this.onChange);
    this.element.addEventListener("lexxy:file-accept", this.onFileAccept);

    document.addEventListener("turbo:before-visit", this.handleBeforeVisit);

    window.addEventListener("beforeunload", this.beforeUnload);
  }

  disconnect() {
    this.element.removeEventListener("lexxy:change", this.onChange);
    this.element.removeEventListener("lexxy:file-accept", this.onFileAccept);
    document.removeEventListener("turbo:before-visit", this.handleBeforeVisit);
    window.removeEventListener("beforeunload", this.beforeUnload);
  }

  onChange = () => {
    this.hasChanges = true;
    const editorEl = this.element.querySelector("lexxy-editor");
    if (editorEl) {
      this.uploadCount = editorEl.querySelectorAll("progress").length;
      this.updateSubmitState();
    }
  };

  onFileAccept = () => {
    this.uploadCount += 1;
    this.updateSubmitState();
  };

  updateSubmitState() {
    if (!this.hasSubmitTarget) return;
    this.submitTarget.disabled = this.uploadCount > 0;
  };

  resetChanges() {
    this.hasChanges = false;
  }

  handleBeforeVisit(event) {
    if (!this.hasChanges) return;

    if (!confirm("You have unsaved changes. Do you really want to leave?")) {
      event.preventDefault();
    }
  }

  beforeUnload = (event) => {
    if (!this.hasChanges) return;

    event.preventDefault();
    event.returnValue = "";
  };
}
