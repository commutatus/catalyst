import { decodeFilterParams } from "catalyst/utils/filter_params";

$(document).on("click", '[data-behaviour="export-select-all"]', function (_e) {
  if ($(this).is(":checked")) {
    $('[data-behaviour="export-checkbox"]').prop("checked", true);
  } else {
    $('[data-behaviour="export-checkbox"]').prop("checked", false);
  }
});

$(document).on("click", '[data-behaviour="export-checkbox"]', function (_e) {
  const container = $(this).closest(".row");
  if (
    container.find('[data-behaviour="export-checkbox"]:checked').length ===
    container.find('[data-behaviour="export-checkbox"]').length
  ) {
    $('[data-behaviour="export-select-all"]').prop("checked", true);
  } else {
    $('[data-behaviour="export-select-all"]').prop("checked", false);
  }
});

$(document).on("click", '[data-behaviour="export-submit"]', function (_e) {
  const currentFilters = getCurrentFilters();
  const $modal = $(this).closest('[data-behaviour="export-modal"]');
  $modal
    .find('[data-behaviour="export-filters-input"]')
    .val(JSON.stringify(currentFilters));
  $modal
    .find('[data-behaviour="export-url-input"]')
    .val(window.location.pathname + window.location.search);

  const selectedIds = $('[data-behaviour="bulk-action-checkbox"]:checked')
    .map(function () {
      return $(this).data("ar-object-id");
    })
    .get();
  $modal
    .find('[data-behaviour="export-selected-ids-input"]')
    .val(selectedIds.join(","));

  const calendarDay = new URLSearchParams(window.location.search).get(
    "calendar_day",
  );
  $modal
    .find('[data-behaviour="export-calendar-day-input"]')
    .val(calendarDay || "");

  const $form = $modal.find('[data-behaviour="export-form-submit"]');
  buildSortInputs($form);

  $form.submit();
});
function buildSortInputs($form) {
  $form.find('input[name^="sort["]').remove();

  const sortParams = {};

  $(".sort-menu__row").each(function () {
    const columnSelect = $(this).find('[data-sort-target="column"]');
    const directionSelect = $(this).find('[data-sort-target="direction"]');
    if (!columnSelect.length || !directionSelect.length) return;

    const column = columnSelect.val();
    const dir = directionSelect.val();
    if (!column || !dir) return;

    const selectedOption = columnSelect.find(`option[value="${column}"]`);
    sortParams[column] = {
      dir,
      type: selectedOption.data("sortDatatype") || "",
    };
  });

  Object.entries(sortParams).forEach(([column, attrs]) => {
    if (attrs.dir) {
      $form.append(
        $("<input>", {
          type: "hidden",
          name: `sort[${column}][dir]`,
          value: attrs.dir,
        }),
      );
    }
    if (attrs.type) {
      $form.append(
        $("<input>", {
          type: "hidden",
          name: `sort[${column}][type]`,
          value: attrs.type,
        }),
      );
    }
  });
}

function getCurrentFilters() {
  const filters = {};

  const searchInput = $('[data-filter-target="searchInput"]');
  if (searchInput.length && searchInput.val().trim()) {
    filters.search = searchInput.val().trim();
  }

  // Get filters from URL parameters as fallback
  const urlParams = new URLSearchParams(window.location.search);
  const urlFilters = urlParams.get("filters");
  if (urlFilters) {
    Object.assign(filters, decodeFilterParams(urlFilters));
  }

  $('[data-filter-target="filterInput"][data-filter-type="multi_select"]').each(
    function () {
      const dbColumn = $(this).data("db-column");
      if (dbColumn) {
        const selectedValues = $(this)
          .next(".menu")
          .find(".menu-item.selected")
          .map(function () {
            return $(this).attr("data-bs-value");
          })
          .get()
          .filter((value) => value && value !== "ct_select_all");
        if (selectedValues.length > 0) {
          if (!filters.multi_select) filters.multi_select = {};
          filters.multi_select[dbColumn] = selectedValues;
        }
      }
    },
  );

  $(
    '[data-filter-target="filterInput"][data-filter-type="single_select"]',
  ).each(function () {
    const $chip = $(this);
    const dbColumn = $chip.data("db-column");
    const selectedOption = $chip
      .next(".menu")
      .find(".menu-item.selected")
      .attr("data-bs-value");
    if (selectedOption) {
      if (!filters.single_select) filters.single_select = {};
      filters.single_select[dbColumn] = selectedOption;
    }
  });

  $('[data-filter-target="filterInput"][data-filter-type="date"]').each(
    function () {
      const $chip = $(this);
      const dbColumn = $chip.data("db-column");
      const value = $chip
        .closest(".position-relative")
        .find('[data-filter-target="filter"]')
        .val();
      if (value) {
        if (!filters.date) filters.date = {};
        filters.date[dbColumn] = value;
      }
    },
  );

  $('[data-filter-target="filterInput"][data-filter-type="range"]').each(
    function () {
      const $chip = $(this);
      const dbColumn = $chip.data("db-column");
      const value = $chip.find("span:last").text().trim();
      if (value) {
        if (!filters.range) filters.range = {};
        filters.range[dbColumn] = value;
      }
    },
  );

  return filters;
}

document.addEventListener("turbo:load", () => {
  const exportModal = $('[data-behaviour="export-modal"]');
  if (!exportModal.length) return;

  // Bootstrap 6 events are native only, so jQuery's .on() never sees them.
  exportModal.each(function () {
    this.addEventListener("hidden.bs.dialog", resetExportModal);
  });
});

function resetExportModal() {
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
  exportContent.removeClass("ct-dialog-content");
}
