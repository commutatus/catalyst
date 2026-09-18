import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import { initializeComponents } from "cm_admin/modules/initialize_components";

const LOADING_OVERLAY_HTML = `
  <div class="custom-action-loading-overlay" data-behaviour="custom-action-loading-overlay">
    <div class="custom-action-loading-spinner">
      <div class="spinner-border" role="status">
        <span class="visually-hidden">Loading...</span>
      </div>
    </div>
  </div>
`;

export default class extends Controller {
  static values = {
    modelName: String,
    actionName: String,
    recordId: String,
  };

  open(event) {
    if (this.fetching) return;

    const modalContainer = document.querySelector(
      "[data-behaviour='custom-action-modal-container']",
    );
    if (
      !this.modelNameValue ||
      !this.actionNameValue ||
      !this.recordIdValue ||
      !modalContainer
    ) {
      return;
    }

    this.fetching = true;

    const routeMount = document.location.href.split("/")[3];
    document.body.insertAdjacentHTML("beforeend", LOADING_OVERLAY_HTML);

    fetch(
      `/${routeMount}/${this.modelNameValue}/${this.recordIdValue}/custom_action_modal/${this.actionNameValue}`,
      { headers: { Accept: "text/html" } },
    )
      .then((response) => {
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        return response.text();
      })
      .then((html) => {
        this.removeLoadingOverlay();
        modalContainer.innerHTML = html;
        const modalElement = modalContainer.children[0];
        const actionModal = new bootstrap.Modal(modalElement);
        actionModal.show();
        initializeComponents(modalElement);
      })
      .catch((error) => {
        console.error("Error:", error);
      })
      .finally(() => {
        this.removeLoadingOverlay();
        this.fetching = false;
      });
  }

  removeLoadingOverlay() {
    document
      .querySelector("[data-behaviour='custom-action-loading-overlay']")
      ?.remove();
  }
}
