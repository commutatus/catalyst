import * as bootstrap from "bootstrap";
import { initializeComponents } from "cm_admin/modules/initialize_components";
window.bootstrap = bootstrap;

const LOADING_OVERLAY_HTML = `
  <div class="custom-action-loading-overlay" data-behaviour="custom-action-loading-overlay">
    <div class="custom-action-loading-spinner">
      <div class="spinner-border" role="status">
        <span class="visually-hidden">Loading...</span>
      </div>
    </div>
  </div>
`;

export function handleFetchModalClick() {
  $('[data-action="fetch-modal"]')
    .off("click")
    .on("click", function (e) {
      const actionName = $(this).attr("data-action_name");
      const modelName = $(this).attr("data-model_name");
      const recordId = $(this).attr("data-record_id");
      const modalContainer = $(
        "[data-behaviour='custom-action-modal-container']",
      );
      const routeMount = document.location.href.split("/")[3];

      if (!actionName || !modelName || !recordId || !modalContainer) return;
      if ($(this).data("fetching")) return;

      $(this).data("fetching", true);

      $("body").append(LOADING_OVERLAY_HTML);

      $.ajax({
        url: `/${routeMount}/${modelName}/${recordId}/custom_action_modal/${actionName}`,
        method: "GET",
        success: function (response) {
          $('[data-behaviour="custom-action-loading-overlay"]').remove();
          modalContainer.html(response);
          const modalElement = modalContainer.children().first();
          const actionModal = new bootstrap.Modal(modalElement);
          actionModal.show();
          initializeComponents(modalElement);
        },
        error: function (error) {
          console.error("Error:", error);
        },
        complete: function () {
          $('[data-behaviour="custom-action-loading-overlay"]').remove();
          $(this).removeData("fetching");
        }.bind(this),
      });
    });
}

["turbo:load", "turbo:frame-load"].forEach((event) => {
  document.addEventListener(event, handleFetchModalClick);
});
