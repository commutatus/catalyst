import { Controller } from "@hotwired/stimulus";

// Swaps a button or link into a loading state (spinner + loading text) while
// a non-Turbo request is in flight, e.g. "Sending OTP…" or "Logging you in…".
// Put the loading text on the element as data-loading-text.
export default class extends Controller {
  connect() {
    this.restoreOnPageShow = (event) => {
      if (event.persisted) this.reset();
    };
    window.addEventListener("pageshow", this.restoreOnPageShow);
  }

  disconnect() {
    window.removeEventListener("pageshow", this.restoreOnPageShow);
  }

  start(event) {
    const element =
      event.type === "submit"
        ? event.submitter || this.element.querySelector("[type='submit']")
        : event.currentTarget;
    if (!element) return;

    if (element.dataset.loading === "true") {
      event.preventDefault();
      return;
    }
    if (event.defaultPrevented || !element.dataset.loadingText) return;

    element.dataset.loading = "true";
    element.dataset.originalHtml = element.innerHTML;
    element.setAttribute("aria-busy", "true");
    element.setAttribute("aria-disabled", "true");
    element.classList.add("is-loading");
    element.innerHTML = `<span class="spinner-border spinner-border-sm" aria-hidden="true"></span><span>${element.dataset.loadingText}</span>`;

    // Disable after the submit has been dispatched so the form still posts
    if (element.tagName === "BUTTON") setTimeout(() => (element.disabled = true), 0);
  }

  reset() {
    this.element.querySelectorAll("[data-loading='true']").forEach((element) => {
      element.innerHTML = element.dataset.originalHtml;
      element.disabled = false;
      element.removeAttribute("aria-busy");
      element.removeAttribute("aria-disabled");
      element.classList.remove("is-loading");
      delete element.dataset.loading;
      delete element.dataset.originalHtml;
    });
  }
}
