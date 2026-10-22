import { Controller } from "@hotwired/stimulus";
import { validateForm } from "cm_admin/controllers/form_validation_controller";

export default class extends Controller {
  submit(event) {
    event.preventDefault();

    const modal = this.element.closest(".modal");
    const form = modal.querySelector("form");
    if (!form) return;

    const submitButton = this.element;
    const spinnerButton = submitButton.parentElement.querySelector(
      '[data-behaviour="custom_form_submit_spinner"]',
    );
    const errorContainer = modal.querySelector(
      '[data-behaviour="modal-error-container"]',
    );

    const submitErrors = validateForm($(form));

    if (submitErrors.length === 0) {
      submitButton.classList.add("visually-hidden");
      spinnerButton.classList.remove("visually-hidden");
      if (errorContainer) {
        errorContainer.classList.add("hidden");
        errorContainer.innerHTML = "";
      }

      let url = form.getAttribute("action");
      if (url.charAt(url.length - 1) === "/") {
        url = url.slice(0, -1);
      }
      url = `${url}.json`;

      const isMultipart =
        form.getAttribute("enctype") === "multipart/form-data";
      const method = (form.getAttribute("method") || "POST").toUpperCase();

      const csrfToken = document
        .querySelector('meta[name="csrf-token"]')
        ?.getAttribute("content");

      const headers = {
        "X-CSRF-Token": csrfToken,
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
        .then((response) => {
          if (!response.ok) {
            return response.json().then((data) => {
              throw data;
            });
          }
          return response.json();
        })
        .then((data) => {
          const redirectUrl = data.redirect_url || window.location.href;
          window.location.href = redirectUrl;
        })
        .catch((error) => {
          submitButton.classList.remove("visually-hidden");
          spinnerButton.classList.add("visually-hidden");
          const errorMessage =
            error?.message || "An error occurred. Please try again.";

          if (errorContainer) {
            errorContainer.classList.remove("hidden");
            errorContainer.innerHTML = `
            <div class="alert-banner-body">
              <div class="alert-banner-icon">
                <i class="fa fa-circle-xmark fs-5 ms-2"></i>
              </div>
              <div class="alert-banner-content">
                <div class="alert-banner-text">${errorMessage}</div>
              </div>
            </div>`;
            errorContainer.scrollIntoView({ behavior: "smooth", block: "start" });
          }
        });
    } else {
      document
        .querySelectorAll(".dropdown-toggle-split")
        .forEach((el) => el.classList.remove("visually-hidden"));
    }
  }
}
