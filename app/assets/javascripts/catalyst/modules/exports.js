import { delegate, queryAll } from "catalyst/utils/dom";
import { decodeFilterParams } from "catalyst/utils/filter_params";

const EXPORT_CHECKBOX = '[data-behaviour="export-checkbox"]';
const EXPORT_SELECT_ALL = '[data-behaviour="export-select-all"]';

function setChecked(selector, checked) {
  queryAll(selector).forEach((checkbox) => {
    checkbox.checked = checked;
  });
}

function setValue(root, selector, value) {
  const input = root.querySelector(selector);
  if (input) input.value = value;
}

delegate("click", EXPORT_SELECT_ALL, (_event, selectAll) => {
  setChecked(EXPORT_CHECKBOX, selectAll.checked);
});

delegate("click", EXPORT_CHECKBOX, (_event, checkbox) => {
  const container = checkbox.closest(".row") ?? document;
  const checkboxes = queryAll(EXPORT_CHECKBOX, container);
  setChecked(
    EXPORT_SELECT_ALL,
    checkboxes.every((box) => box.checked),
  );
});

delegate("click", '[data-behaviour="export-submit"]', (_event, button) => {
  const modal = button.closest('[data-behaviour="export-modal"]');
  if (!modal) return;

  setValue(
    modal,
    '[data-behaviour="export-filters-input"]',
    JSON.stringify(getCurrentFilters()),
  );
  setValue(
    modal,
    '[data-behaviour="export-url-input"]',
    window.location.pathname + window.location.search,
  );

  const selectedIds = queryAll(
    '[data-behaviour="bulk-action-checkbox"]:checked',
  ).map((checkbox) => checkbox.dataset.arObjectId);
  setValue(
    modal,
    '[data-behaviour="export-selected-ids-input"]',
    selectedIds.join(","),
  );

  const calendarDay = new URLSearchParams(window.location.search).get(
    "calendar_day",
  );
  setValue(
    modal,
    '[data-behaviour="export-calendar-day-input"]',
    calendarDay || "",
  );

  const form = modal.querySelector('[data-behaviour="export-form-submit"]');
  if (!form) return;
  buildSortInputs(form);
  // The form opts out of Turbo; a native submit keeps the full-page POST.
  form.submit();
});

function appendHiddenInput(form, name, value) {
  const input = document.createElement("input");
  input.type = "hidden";
  input.name = name;
  input.value = value;
  form.appendChild(input);
}

function buildSortInputs(form) {
  queryAll('input[name^="sort["]', form).forEach((input) => input.remove());

  const sortParams = {};

  queryAll(".sort-menu__row").forEach((row) => {
    const columnSelect = row.querySelector('[data-sort-target="column"]');
    const directionSelect = row.querySelector('[data-sort-target="direction"]');
    if (!columnSelect || !directionSelect) return;

    const column = columnSelect.value;
    const dir = directionSelect.value;
    if (!column || !dir) return;

    // The column picker may be a combobox rather than a <select>, so look
    // for a matching <option> instead of reading .options.
    const selectedOption = columnSelect.nextElementSibling?.querySelector(
      `.menu-item[data-bs-value="${CSS.escape(column)}"]`,
    );
    sortParams[column] = {
      dir,
      type: selectedOption?.dataset.sortDatatype || "",
    };
  });

  Object.entries(sortParams).forEach(([column, attrs]) => {
    if (attrs.dir) appendHiddenInput(form, `sort[${column}][dir]`, attrs.dir);
    if (attrs.type)
      appendHiddenInput(form, `sort[${column}][type]`, attrs.type);
  });
}

function filterChips(type) {
  return queryAll(
    `[data-filter-target="filterInput"][data-filter-type="${type}"]`,
  );
}

function selectedMenuValues(chip) {
  const menu = chip.nextElementSibling;
  if (!menu?.matches(".menu")) return [];
  return queryAll(".menu-item.selected", menu).map((item) =>
    item.getAttribute("data-bs-value"),
  );
}

function getCurrentFilters() {
  const filters = {};

  const search = document
    .querySelector('[data-filter-target="searchInput"]')
    ?.value.trim();
  if (search) filters.search = search;

  // Get filters from URL parameters as fallback
  const urlFilters = new URLSearchParams(window.location.search).get("filters");
  if (urlFilters) {
    Object.assign(filters, decodeFilterParams(urlFilters));
  }

  filterChips("multi_select").forEach((chip) => {
    const dbColumn = chip.dataset.dbColumn;
    if (!dbColumn) return;
    const selectedValues = selectedMenuValues(chip).filter(
      (value) => value && value !== "ct_select_all",
    );
    if (selectedValues.length > 0) {
      filters.multi_select ??= {};
      filters.multi_select[dbColumn] = selectedValues;
    }
  });

  filterChips("single_select").forEach((chip) => {
    const [selectedOption] = selectedMenuValues(chip);
    if (selectedOption) {
      filters.single_select ??= {};
      filters.single_select[chip.dataset.dbColumn] = selectedOption;
    }
  });

  filterChips("date").forEach((chip) => {
    const value = chip
      .closest(".position-relative")
      ?.querySelector('[data-filter-target="filter"]')?.value;
    if (value) {
      filters.date ??= {};
      filters.date[chip.dataset.dbColumn] = value;
    }
  });

  filterChips("range").forEach((chip) => {
    const spans = chip.querySelectorAll("span");
    const value = spans[spans.length - 1]?.textContent.trim();
    if (value) {
      filters.range ??= {};
      filters.range[chip.dataset.dbColumn] = value;
    }
  });

  return filters;
}

document.addEventListener("turbo:load", () => {
  queryAll('[data-behaviour="export-modal"]').forEach((modal) => {
    modal.addEventListener("hidden.bs.dialog", resetExportModal);
  });
});

function toggleAll(selector, className, force) {
  queryAll(selector).forEach((element) => {
    element.classList.toggle(className, force);
  });
}

function resetExportModal() {
  queryAll("[data-behaviour='export-modal-title']").forEach((title) => {
    title.textContent = "Export Data";
  });
  toggleAll("[data-behaviour='export-processing']", "hidden", true);
  toggleAll("[data-behaviour='export-form-container']", "hidden", false);
  toggleAll("[data-behaviour='export-modal-footer']", "hidden", false);
  toggleAll(
    "[data-behaviour='export-modal-content']",
    "export-modal-content",
    true,
  );
  toggleAll(
    "[data-behaviour='export-modal-content']",
    "ct-dialog-content",
    false,
  );
}
