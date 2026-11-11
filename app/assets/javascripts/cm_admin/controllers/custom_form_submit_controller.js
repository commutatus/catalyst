import { Controller } from "@hotwired/stimulus";
import { Turbo } from "@hotwired/turbo-rails";
import { validateForm } from "cm_admin/controllers/form_validation_controller";
import { initializeComponents } from "cm_admin/modules/initialize_components";

const TURBO_STREAM = "text/vnd.turbo-stream.html";

export default class extends Controller {
  submit(event) {
    event.preventDefault();

    const modal = this.element.closest(".dialog");
    const form = modal.querySelector("form");
    if (!form) return;

    const submitButton = this.element;
    const spinnerButton = submitButton.parentElement.querySelector(
      '[data-behaviour="custom_form_submit_spinner"]',
    );
    const errorContainer = modal.querySelector(
      '[data-behaviour="modal-error-container"]',
    );
    const successContainer = modal.querySelector(
      '[data-behaviour="modal-success-container"]',
    );

    const submitErrors = validateForm($(form));

    if (submitErrors.length === 0) {
      submitButton.classList.add("visually-hidden");
      spinnerButton.classList.remove("visually-hidden");
      if (errorContainer) {
        errorContainer.classList.add("hidden");
        errorContainer.innerHTML = "";
      }
      if (successContainer) {
        successContainer.classList.add("hidden");
        successContainer.innerHTML = "";
      }

      // A modal whose body the server can re-render (custom actions) accepts a Turbo Stream: on a
      // failed submit the server sends the whole body back, with the error alert and field errors.
      // Successes, and modals without such a body (bulk actions), still get JSON.
      const acceptsTurboStream = modal.querySelector("[data-cm-modal-body]");
      let url = form.getAttribute("action");
      if (url.charAt(url.length - 1) === "/") {
        url = url.slice(0, -1);
      }
      if (!acceptsTurboStream) url = `${url}.json`;

      const isMultipart =
        form.getAttribute("enctype") === "multipart/form-data";
      const method = (form.getAttribute("method") || "POST").toUpperCase();

      const csrfToken = document
        .querySelector('meta[name="csrf-token"]')
        ?.getAttribute("content");

      const headers = {
        "X-CSRF-Token": csrfToken,
        Accept: acceptsTurboStream
          ? `${TURBO_STREAM}, application/json`
          : "application/json",
      };

      form.querySelectorAll('[data-converted-time="true"]').forEach((el) => {
        const utcValue = el.getAttribute("data-utc-value");
        if (utcValue) {
          el.value = utcValue;
        }
      });

      let body;
      if (isMultipart) {
        body = new FormData(form);
      } else {
        body = new URLSearchParams(new FormData(form));
        headers["Content-Type"] = "application/x-www-form-urlencoded";
      }

      fetch(url, { method, headers, body })
        .then(async (response) => {
          const contentType = response.headers.get("Content-Type") || "";
          if (contentType.includes(TURBO_STREAM)) {
            Turbo.renderStreamMessage(await response.text());
            await new Promise((resolve) => requestAnimationFrame(resolve));
            this.showSubmitButton(submitButton, spinnerButton);
            initializeComponents();
            modal
              .querySelector('[data-behaviour="modal-error-container"]')
              ?.scrollIntoView({ behavior: "smooth", block: "start" });
            return null;
          }
          if (!response.ok) {
            return response.json().then((data) => {
              throw data;
            });
          }
          return response.json();
        })
        .then((data) => {
          if (!data) return;
          const redirectUrl = data.redirect_url || window.location.href;
          window.location.href = redirectUrl;
        })
        .catch((error) => {
          this.showSubmitButton(submitButton, spinnerButton);
          const errorMessage =
            error?.message || "An error occurred. Please try again.";

          if (successContainer && error?.success_message) {
            successContainer.classList.remove("hidden");
            successContainer.innerHTML = `
            <div class="alert-banner-icon flex-shrink-0" aria-hidden="true">
              <i class="${error.success_icon || "fa fa-check-circle"}"></i>
            </div>
            <div class="alert-banner-content">
              ${
                error.success_header
                  ? `<p class="alert-heading alert-banner-header fw-semibold mb-1">${error.success_header}</p>`
                  : ""
              }
              <div class="alert-banner-text">${error.success_message}</div>
            </div>`;
          }

          if (errorContainer) {
            errorContainer.classList.remove("hidden");
            errorContainer.innerHTML = `
            <div class="alert-banner-icon flex-shrink-0" aria-hidden="true">
              <i class="${error.error_icon || "fa fa-circle-xmark"}"></i>
            </div>
            <div class="alert-banner-content">
              ${
                error.error_header
                  ? `<p class="alert-heading alert-banner-header fw-semibold mb-1">${error.error_header}</p>`
                  : ""
              }
              <div class="alert-banner-text">${errorMessage}</div>
            </div>`;
            errorContainer.scrollIntoView({
              behavior: "smooth",
              block: "start",
            });
          }
        });
    } else {
      document
        .querySelectorAll(".menu-toggle-split")
        .forEach((el) => el.classList.remove("visually-hidden"));
    }
  }

  showSubmitButton(submitButton, spinnerButton) {
    submitButton.classList.remove("visually-hidden");
    spinnerButton.classList.add("visually-hidden");
  }
}
