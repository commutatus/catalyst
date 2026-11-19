import { Controller } from "@hotwired/stimulus";

// Shows a loading indicator in place of the submit button while a form
// submission is in flight, and disables the button so the form can't be
// submitted twice. These forms perform full page loads, so the loading
// state clears when the response renders; the pageshow handler restores
// it if the browser serves this page from the back/forward cache.
export default class extends Controller {
  static targets = ["submit", "loading"];

  connect() {
    this.restore = this.restore.bind(this);
    window.addEventListener("pageshow", this.restore);
  }

  disconnect() {
    window.removeEventListener("pageshow", this.restore);
  }

  start() {
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = true;
      this.submitTarget.classList.add("visually-hidden");
    }
    if (this.hasLoadingTarget)
      this.loadingTarget.classList.remove("visually-hidden");
  }

  restore() {
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = false;
      this.submitTarget.classList.remove("visually-hidden");
    }
    if (this.hasLoadingTarget)
      this.loadingTarget.classList.add("visually-hidden");
  }
}
