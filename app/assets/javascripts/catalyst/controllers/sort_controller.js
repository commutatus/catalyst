import { Controller } from "@hotwired/stimulus";

import { getFilteredData } from "catalyst/controllers/filter_controller";
import {
  selectComboboxValues,
  setComboboxOptions,
} from "catalyst/controllers/select_controller";

export default class extends Controller {
  static targets = [
    "container",
    "template",
    "row",
    "drag",
    "delete",
    "allOptions",
    "column",
    "direction",
    "icon",
    "label",
    "addButton",
    "badge",
  ];

  connect() {
    this.updateRowControls();
    this.updateSortColumnOptions();

    if (typeof Sortable !== "undefined" && this.hasContainerTarget) {
      this.sortable = Sortable.create(this.containerTarget, {
        handle: ".drag-handle",
        animation: 150,
        onEnd: () => this.applySort(),
      });
    }
  }

  disconnect() {
    if (this.sortable) {
      this.sortable.destroy();
      this.sortable = null;
    }
  }

  add(event) {
    event.preventDefault();

    const templateElement = this.templateTarget.content.firstElementChild;
    const wrapper = templateElement.cloneNode(true);
    this.containerTarget.appendChild(wrapper);
    this.updateRowControls();
    this.updateSortColumnOptions();
  }

  remove(event) {
    event.preventDefault();

    const row = event.currentTarget.closest('[data-sort-target="row"]');
    if (!row) return;

    row.remove();
    this.updateRowControls();
    this.updateSortColumnOptions();
    this.applySort();
  }

  sortChanged() {
    this.updateSortColumnOptions();
    this.updateRowControls();
    this.applySort();
  }

  reset(event) {
    event.preventDefault();
    getFilteredData(null, null, null, {});
    location.reload();
  }

  applySort() {
    const sortParams = this.buildSortParams();
    this.updateSortButton(sortParams);
    getFilteredData(null, null, null, sortParams);
  }

  buildSortParams() {
    const sortParams = {};

    this.rowTargets.forEach((row) => {
      const columnSelect = row.querySelector('[data-sort-target="column"]');
      const directionSelect = row.querySelector(
        '[data-sort-target="direction"]',
      );
      if (!columnSelect || !directionSelect) return;

      const column = columnSelect.value;
      const dir = directionSelect.value;
      if (!column || !dir) return;

      const selectedItem = columnSelect.nextElementSibling?.querySelector(
        `.menu-item[data-bs-value="${CSS.escape(column)}"]`,
      );
      const type = selectedItem?.dataset.sortDatatype;
      const sortEntry = { dir };
      if (type) sortEntry.type = type;
      sortParams[column] = sortEntry;
    });

    return sortParams;
  }

  updateSortButton(sortParams) {
    const firstColumn = Object.keys(sortParams)[0];
    const firstDirection = firstColumn ? sortParams[firstColumn]?.dir : null;
    const iconClasses = {
      asc: "fa-duotone fa-solid fa-arrow-up-short-wide",
      desc: "fa-duotone fa-solid fa-arrow-down-short-wide",
      none: "fa-solid fa-arrow-down-arrow-up",
    };

    let displayName = "Sort";
    if (firstColumn && firstDirection) {
      const columnSelect = this.rowTargets[0]?.querySelector(
        '[data-sort-target="column"]',
      );
      const selectedItem = columnSelect?.nextElementSibling?.querySelector(
        `.menu-item[data-bs-value="${CSS.escape(firstColumn)}"]`,
      );
      displayName = selectedItem?.dataset.displayName || firstColumn;
    }

    const classesToRemove = Object.values(iconClasses).flatMap((className) =>
      className.split(" "),
    );
    const iconDirection = iconClasses[firstDirection] ? firstDirection : "none";
    this.iconTarget.classList.remove(...classesToRemove);
    this.iconTarget.classList.add(...iconClasses[iconDirection].split(" "));
    this.labelTarget.textContent = displayName;

    if (this.hasBadgeTarget) {
      const extraCount = Math.max(0, Object.keys(sortParams).length - 1);
      this.badgeTarget.classList.toggle("hidden", extraCount === 0);
      this.badgeTarget.textContent = `+ ${extraCount}`;
    }
  }

  updateSortColumnOptions() {
    if (!this.hasAllOptionsTarget) return;

    const allOptions = Array.from(
      this.allOptionsTarget.content.querySelectorAll("option"),
    ).map((option) => ({
      value: option.value,
      text: option.textContent,
      sortDatatype: option.dataset.sortDatatype,
      displayName: option.dataset.displayName,
    }));

    const selectedValues = this.rowTargets
      .map((row) => row.querySelector('[data-sort-target="column"]')?.value)
      .filter((value) => value);

    this.rowTargets.forEach((row) => {
      const select = row.querySelector('[data-sort-target="column"]');
      if (!select) return;

      const currentValue = select.value;
      const options = allOptions
        .filter(
          (optionData) =>
            optionData.value === currentValue ||
            !selectedValues.includes(optionData.value),
        )
        .map((optionData) => [
          optionData.text,
          optionData.value,
          {
            sortDatatype: optionData.sortDatatype,
            displayName: optionData.displayName,
          },
        ]);

      setComboboxOptions(select, options);
      if (currentValue && options.some(([, value]) => value === currentValue)) {
        selectComboboxValues(select, [currentValue]);
      }
    });

    if (this.hasAddButtonTarget) {
      this.addButtonTarget.disabled =
        selectedValues.length >= allOptions.length;
    }
  }

  updateRowControls() {
    const selectedCount = this.rowTargets.filter((row) => {
      const select = row.querySelector('[data-sort-target="column"]');
      return select && select.value;
    }).length;
    const hasMultipleSelected = selectedCount > 1;

    this.dragTargets.forEach((element) => {
      element.classList.toggle("hidden", !hasMultipleSelected);
    });

    this.deleteTargets.forEach((element) => {
      element.classList.toggle("hidden", !hasMultipleSelected);
    });
  }
}
