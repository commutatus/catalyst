import { Controller } from "@hotwired/stimulus";
import { getFilteredData } from "cm_admin/controllers/filter_controller";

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
    "badge"
  ];

  connect() {
    this.updateRowControls();
    this.updateSortColumnOptions();

    if (typeof Sortable !== "undefined" && this.hasContainerTarget) {
      this.sortable = Sortable.create(this.containerTarget, {
        handle: ".drag-handle",
        animation: 150,
        onEnd: () => this.applySort()
      });
    }

    if (!this.hasSortParams()) {
      this.applySort();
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
        '[data-sort-target="direction"]'
      );
      if (!columnSelect || !directionSelect) return;

      const column = columnSelect.value;
      const dir = directionSelect.value;
      if (!column || !dir) return;

      const selectedOption = Array.from(columnSelect.options).find(
        (option) => option.value === column
      );
      const type = selectedOption?.dataset?.sortDatatype;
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
      none: "fa-solid fa-arrow-down-arrow-up"
    };

    let displayName = "Sort";
    if (firstColumn && firstDirection) {
      const columnSelect = this.rowTargets[0]?.querySelector(
        '[data-sort-target="column"]'
      );
      const selectedOption = Array.from(columnSelect?.options || []).find(
        (option) => option.value === firstColumn
      );
      displayName = selectedOption?.dataset.displayName || firstColumn;
    }

    const classesToRemove = Object.values(iconClasses).flatMap((className) =>
      className.split(" ")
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

  hasSortParams() {
    const params = new URLSearchParams(window.location.search);
    return Array.from(params.keys()).some((key) => key.startsWith("sort["));
  }

  updateSortColumnOptions() {
    if (!this.hasAllOptionsTarget) return;

    const allOptions = Array.from(
      this.allOptionsTarget.content.querySelectorAll("option")
    ).map((option) => ({
      value: option.value,
      text: option.textContent,
      sortDatatype: option.dataset.sortDatatype,
      displayName: option.dataset.displayName
    }));

    const selectedValues = this.rowTargets
      .map((row) => row.querySelector('[data-sort-target="column"]')?.value)
      .filter((value) => value);

    this.rowTargets.forEach((row) => {
      const select = row.querySelector('[data-sort-target="column"]');
      if (!select) return;

      const currentValue = select.value;
      select.innerHTML = "";

      if (!currentValue) {
        const placeholder = document.createElement("option");
        placeholder.value = "";
        placeholder.textContent = "Select Column";
        select.appendChild(placeholder);
      }

      allOptions.forEach((optionData) => {
        if (
          selectedValues.includes(optionData.value) &&
          optionData.value !== currentValue
        ) {
          return;
        }

        const option = document.createElement("option");
        option.value = optionData.value;
        option.textContent = optionData.text;
        option.dataset.displayName = optionData.displayName;
        if (optionData.sortDatatype) {
          option.dataset.sortDatatype = optionData.sortDatatype;
        }

        if (optionData.value === currentValue) {
          option.selected = true;
        }
        select.appendChild(option);
      });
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
