$(document).on("click", '[data-behaviour="export-select-all"]', function (e) {
  if ($(this).is(":checked")) {
    $('[data-behaviour="export-checkbox"]').prop("checked", true);
  } else {
    $('[data-behaviour="export-checkbox"]').prop("checked", false);
  }
});

$(document).on("click", '[data-behaviour="export-checkbox"]', function (e) {
  const container = $(this).closest(".row");
  if (
    container.find('[data-behaviour="export-checkbox"]:checked').length ==
    container.find('[data-behaviour="export-checkbox"]').length
  ) {
    $('[data-behaviour="export-select-all"]').prop("checked", true);
  } else {
    $('[data-behaviour="export-select-all"]').prop("checked", false);
  }
});

$(document).on("click", '[data-behaviour="export-submit"]', function (e) {
  e.preventDefault();
  
  const exportForm = $('[data-behaviour="export-form-submit"]');
  const exportFormBody = $("[data-behaviour='export-form-container']");
  const exportProcessing = $("[data-behaviour='export-processing']");
  const exportTitle = $("[data-behaviour='export-modal-title']");
  const exportFooter = $("[data-behaviour='export-modal-footer']");
  const exportContent = $("[data-behaviour='export-modal-content']");
  
  exportFormBody.addClass("hidden");
  exportFooter.addClass("hidden");
  exportProcessing.removeClass("hidden");
  exportContent.removeClass("export-modal-content");
  exportContent.addClass("modal-content");
  
  $.ajax({
    url: exportForm.attr('action'),
    type: exportForm.attr('method') || 'POST',
    data: exportForm.serialize(),
    dataType: 'json',
    success: function(response) {
      if (response && response.success) {
        exportTitle.html("Export Queued");
        const successMessage = `
          <p>You’ll receive the exported file shortly via email and in the File Exports tab.
          <a href="${response.file_export_url}">View the File Export record.</a></p>
        `;
        exportProcessing.html(successMessage);
      }
    },
    error: function(xhr, status, error) {
      exportTitle.html("Export Failed");
      exportProcessing.html(`
        <p>There was an error processing your export. Please try again.</p>
      `);
    }
  });
});

document.addEventListener("turbo:load", function () {
  const exportModal = document.querySelector('[data-behaviour="export-modal"]');
  if (!exportModal) return;

  exportModal.addEventListener("hidden.bs.modal", function () {
    const exportFormBody = $("[data-behaviour='export-form-container']");
    const exportProcessing = $("[data-behaviour='export-processing']");
    const exportTitle = $("[data-behaviour='export-modal-title']");
    const exportFooter = $("[data-behaviour='export-modal-footer']");
    const exportContent = $("[data-behaviour='export-modal-content']");
    exportTitle.html("Export Data");
    exportProcessing.addClass("hidden");
    exportFormBody.removeClass("hidden");
    exportFooter.removeClass("hidden");
    exportContent.addClass("export-modal-content");
    exportContent.removeClass("modal-content");
  });
});
