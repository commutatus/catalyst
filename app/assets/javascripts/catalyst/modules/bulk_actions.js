import { delegate, queryAll } from "catalyst/utils/dom";

const CHECKBOX = '[data-behaviour="bulk-action-checkbox"]';
const SELECT_ALL = '[data-behaviour="bulk-action-select-all"]';
const BULK_ACTION_SECTION = '[data-section="ct-bulk-action"]';

let lastCheckedCheckbox = null;

function setChecked(selector, checked) {
  queryAll(selector).forEach((checkbox) => {
    checkbox.checked = checked;
  });
}

function toggleBulkActionSection(show) {
  queryAll(BULK_ACTION_SECTION).forEach((section) => {
    section.classList.toggle("hidden", !show);
  });
}

function updateSelectedCount(count) {
  queryAll('[data-section="ct-selected-count"]').forEach((element) => {
    element.classList.toggle("hidden", count === 0);
  });
  queryAll('[data-behaviour="selected-count-number"]').forEach((element) => {
    element.textContent = count;
  });
}

function setSelectedIds() {
  const selectedIds = queryAll(`${CHECKBOX}:checked`).map(
    (checkbox) => checkbox.dataset.arObjectId,
  );

  const url = new URL(window.location.href);
  if (selectedIds.length > 0) {
    url.searchParams.set("selected_ids", selectedIds.join(","));
  } else {
    url.searchParams.delete("selected_ids");
  }
  toggleBulkActionSection(selectedIds.length > 0);

  window.history.replaceState({}, "", url.toString());
  updateSelectedCount(selectedIds.length);
  updateBulkActionForm(selectedIds);
}

function updateBulkActionForm(selectedIds) {
  queryAll(`${BULK_ACTION_SECTION} form`).forEach((form) => {
    let input = form.querySelector('[name="selected_ids"]');
    if (!input) {
      input = document.createElement("input");
      input.type = "hidden";
      input.name = "selected_ids";
      form.appendChild(input);
    }
    input.value = selectedIds.join(",");
  });
}

export function checkSelectedIds() {
  const urlParams = new URLSearchParams(window.location.search);
  const selectedIds = urlParams.get("selected_ids")
    ? urlParams.get("selected_ids").split(",")
    : [];

  setChecked(CHECKBOX, false);
  setChecked(SELECT_ALL, false);

  if (selectedIds.length) {
    selectedIds.forEach((id) => {
      setChecked(`${CHECKBOX}[data-ar-object-id="${CSS.escape(id)}"]`, true);
    });
    if (selectedIds.length === queryAll(CHECKBOX).length) {
      setChecked(SELECT_ALL, true);
    }
  } else {
    urlParams.delete("selected_ids");
    window.history.replaceState(
      {},
      "",
      `${window.location.pathname}?${urlParams.toString()}`,
    );
  }

  setSelectedIds();
}

document.addEventListener("turbo:load", () => {
  lastCheckedCheckbox = null;
  if (document.querySelector("div.ct-index-page")) checkSelectedIds();
});

delegate("click", CHECKBOX, (event, checkbox) => {
  // Shift-click checks or unchecks every box between this one and the last.
  if (
    event.shiftKey &&
    lastCheckedCheckbox &&
    lastCheckedCheckbox !== checkbox
  ) {
    const allCheckboxes = queryAll(CHECKBOX);
    const currentIndex = allCheckboxes.indexOf(checkbox);
    const lastIndex = allCheckboxes.indexOf(lastCheckedCheckbox);
    allCheckboxes
      .slice(
        Math.min(currentIndex, lastIndex),
        Math.max(currentIndex, lastIndex) + 1,
      )
      .forEach((box) => {
        box.checked = checkbox.checked;
      });
  }

  lastCheckedCheckbox = checkbox;
  setSelectedIds();
});

delegate("click", SELECT_ALL, (_event, selectAll) => {
  setChecked(CHECKBOX, selectAll.checked);
  lastCheckedCheckbox = null;
  setSelectedIds();
});
