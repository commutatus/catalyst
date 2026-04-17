import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["submit"];

  connect() {
    this.hasChanges = false;

    this.handleBeforeVisit = this.handleBeforeVisit.bind(this);

    this.element.addEventListener("lexxy:change", this.onChange);

    document.addEventListener("turbo:before-visit", this.handleBeforeVisit);

    window.addEventListener("beforeunload", this.beforeUnload);
  }

  disconnect() {
    this.element.removeEventListener("lexxy:change", this.onChange);
    document.removeEventListener("turbo:before-visit", this.handleBeforeVisit);
    window.removeEventListener("beforeunload", this.beforeUnload);
  }

  onChange = () => {
    this.hasChanges = true;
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
