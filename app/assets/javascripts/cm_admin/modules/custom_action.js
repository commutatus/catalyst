import * as bootstrap from "bootstrap";
import { initializeComponents } from "cm_admin/modules/initialize_components";
window.bootstrap = bootstrap;

export function handleFetchModalClick() {
  $('[data-action="fetch-modal"]').on("click", function (e) {
    const actionName = $(this).attr("data-action_name");
    const modelName = $(this).attr("data-model_name");
    const recordId = $(this).attr("data-record_id");
    const modalContainer = $(
      "[data-behaviour='custom-action-modal-container']"
    );
    const routeMount = document.location.href.split("/")[3];

    if (!actionName || !modelName || !recordId || !modalContainer) return;
    $.ajax({
      url: `/${routeMount}/${modelName}/${recordId}/custom_action_modal/${actionName}`,
      method: "GET",
      success: function (response) {
        modalContainer.html(response);
        const modalElement = modalContainer.children().first();
        const actionModal = new bootstrap.Dialog(modalElement[0]);
        actionModal.show();
        initializeComponents(modalElement);
      },
      error: function (error) {
        console.error("Error:", error);
      }
    });
  });
}

["turbo:load", "turbo:frame-load"].forEach((event) => {
  document.addEventListener(event, handleFetchModalClick);
});
