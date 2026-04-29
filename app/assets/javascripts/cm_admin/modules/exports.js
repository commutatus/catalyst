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
  const currentFilters = getCurrentFilters();
  const $modal = $(this).closest('[data-behaviour="export-modal"]');
  $modal.find('[data-behaviour="export-filters-input"]').val(JSON.stringify(currentFilters));
  $modal.find('[data-behaviour="export-url-input"]').val(window.location.pathname + window.location.search);

  const selectedIds = $('[data-behaviour="bulk-action-checkbox"]:checked')
    .map(function () {
      return $(this).data("ar-object-id");
    })
    .get();
  $modal.find('[data-behaviour="export-selected-ids-input"]').val(selectedIds.join(","));

  let sortColumn = $('[data-behaviour="sort-column"]').val() || '';
  let sortDirection = $('[data-behaviour="sort-direction"]:checked').val() || '';
  let sortDatatype = $('[data-behaviour="sort-column"] option:selected').data("sortDatatype") || '';

  if (!sortColumn) {
    const urlParams = new URLSearchParams(window.location.search);
    sortColumn = urlParams.get('sort_column') || '';
    sortDirection = urlParams.get('sort_direction') || '';
    sortDatatype = urlParams.get('sort_datatype') || '';
  }

  var $form = $modal.find('[data-behaviour="export-form-submit"]');
  $form.find('input[name="sort_column"], input[name="sort_direction"], input[name="sort_datatype"]').remove();
  if (sortColumn) {
    $form.append($('<input>', { type: 'hidden', name: 'sort_column', value: sortColumn }));
    $form.append($('<input>', { type: 'hidden', name: 'sort_direction', value: sortDirection }));
    $form.append($('<input>', { type: 'hidden', name: 'sort_datatype', value: sortDatatype }));
  }

  $form.submit();
});
function getCurrentFilters() {
  const filters = {};

  const searchInput = $('[data-behaviour="input-search"]');
  if (searchInput.length && searchInput.val().trim()) {
    filters.search = searchInput.val().trim();
  }

  // Get filters from URL parameters as fallback
  const urlParams = new URLSearchParams(window.location.search);
  const urlFilters = urlParams.get("filters");
  if (urlFilters) {
    try {
      const urlFiltersObj = JSON.parse(urlFilters);
      Object.assign(filters, urlFiltersObj);
    } catch (e) {
      console.error("Error parsing URL filters:", e);
    }
  }

  $('[data-behaviour="multi-select-filter-wrapper"]').each(function () {
    const $wrapper = $(this);
    const dbColumn = $wrapper
      .find('[data-behaviour="filter-input"]')
      .data("db-column");
    if (dbColumn) {
      const selectedValues = [];
      $wrapper
        .find('[data-behaviour="multi-select-filter-checkbox"]:checked')
        .each(function () {
          selectedValues.push($(this).data("value"));
        });
      if (selectedValues.length > 0) {
        if (!filters.multi_select) filters.multi_select = {};
        filters.multi_select[dbColumn] = selectedValues;
      }
    }
  });

  $('[data-behaviour="filter-input"][data-filter-type="single_select"]').each(
    function () {
      const $chip = $(this);
      const dbColumn = $chip.data("db-column");
      const value = $chip.find("span:last").text().trim();
      if (value && value !== dbColumn) {
        if (!filters.single_select) filters.single_select = {};
        const selectedOption = $(
          `.list-item[data-value][data-db-column="${dbColumn}"].selected`
        ).data("value");
        if (selectedOption) {
          filters.single_select[dbColumn] = selectedOption;
        }
      }
    }
  );

  $('[data-behaviour="filter-input"][data-filter-type="date"]').each(
    function () {
      const $chip = $(this);
      const dbColumn = $chip.data("db-column");
      const value = $chip.find("span:last").text().trim();
      if (value) {
        if (!filters.date) filters.date = {};
        filters.date[dbColumn] = value;
      }
    }
  );

  $('[data-behaviour="filter-input"][data-filter-type="range"]').each(
    function () {
      const $chip = $(this);
      const dbColumn = $chip.data("db-column");
      const value = $chip.find("span:last").text().trim();
      if (value) {
        if (!filters.range) filters.range = {};
        filters.range[dbColumn] = value;
      }
    }
  );

  return filters;
}

document.addEventListener("turbo:load", function () {
  const exportModal = $('[data-behaviour="export-modal"]');
  if (!exportModal.length) return;

  exportModal.on("hidden.bs.modal", function () {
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
