import { Controller } from "@hotwired/stimulus";
import { Turbo } from "@hotwired/turbo-rails";

import { initializeComponents } from "catalyst/modules/initialize_components";

export default class extends Controller {
  static values = {
    modelName: String,
    actionName: String,
    recordId: String,
  };

  open(_event) {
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
    this.showLoadingOverlay();

    fetch(
      `/${routeMount}/${this.modelNameValue}/${this.recordIdValue}/custom_action_modal/${this.actionNameValue}`,
      { headers: { Accept: "text/vnd.turbo-stream.html" } },
    )
      .then((response) => {
        if (!response.ok && response.status !== 403)
          throw new Error(`HTTP ${response.status}`);
        return response.text().then((html) => ({ html, ok: response.ok }));
      })
      .then(async ({ html, ok }) => {
        this.removeLoadingOverlay();
        Turbo.renderStreamMessage(html);
        if (!ok) return;
        await new Promise((resolve) => requestAnimationFrame(resolve));
        const modalElement = modalContainer.children[0];
        if (!modalElement) return;
        const actionModal = new window.bootstrap.Dialog(modalElement);
        actionModal.show();
        initializeComponents();
      })
      .catch((error) => {
        console.error("Error:", error);
      })
      .finally(() => {
        this.removeLoadingOverlay();
        this.fetching = false;
      });
  }

  showLoadingOverlay() {
    const template = document.querySelector(
      "#custom-action-loading-overlay-template",
    );
    if (!template) return;

    document.body.appendChild(template.content.cloneNode(true));
  }

  removeLoadingOverlay() {
    document
      .querySelector("[data-behaviour='custom-action-loading-overlay']")
      ?.remove();
  }
}
