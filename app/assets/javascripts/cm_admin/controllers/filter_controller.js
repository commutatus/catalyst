import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import { syncCombobox } from "cm_admin/controllers/select_controller";
import {
  decodeFilterParams,
  encodeFilterParams,
} from "cm_admin/utils/filter_params";
import { markViewChanged } from "cm_admin/utils/view_state";

const FILTER_INPUT_SELECTOR = '[data-filter-target="filterInput"]';
const FILTER_FIELD_SELECTOR = '[data-filter-target="filter"]';
const SELECT_OPTION_SELECTOR = ".menu-item[data-bs-value]";
const SELECT_ALL_VALUE = "cm_select_all";
const SELECT_ALL_OPTION_SELECTOR = `${SELECT_OPTION_SELECTOR}[data-bs-value="${SELECT_ALL_VALUE}"]`;
const UNSAFE_PARAM_KEYS = ["__proto__", "constructor", "prototype"];

function hasValue(value) {
  return (
    value !== undefined &&
    value !== null &&
    value !== "" &&
    (!Array.isArray(value) || value.length > 0)
  );
}

export function hasActiveFilters(filters = {}) {
  return Object.values(filters).some((value) => {
    if (value && typeof value === "object" && !Array.isArray(value)) {
      return Object.values(value).some(hasValue);
    }

    return hasValue(value);
  });
}

function paramPath(key) {
  return key.replace(/\]/g, "").split("[").filter(Boolean);
}

function setParam(object, path, value, append = false) {
  if (!path.length || path.some((key) => UNSAFE_PARAM_KEYS.includes(key)))
    return;

  const finalKey = path.at(-1);
  let parent = object;
  for (const key of path.slice(0, -1)) {
    if (!parent[key] || typeof parent[key] !== "object") parent[key] = {};
    parent = parent[key];
  }

  if (append) {
    if (!Array.isArray(parent[finalKey])) parent[finalKey] = [];
    parent[finalKey].push(value);
  } else {
    parent[finalKey] = value;
  }
}

function deleteParam(object, path) {
  const parents = [];
  let parent = object;
  for (const key of path.slice(0, -1)) {
    if (!parent[key] || typeof parent[key] !== "object") return;
    parents.push([parent, key]);
    parent = parent[key];
  }
  delete parent[path.at(-1)];
  for (const [container, key] of parents.reverse()) {
    if (Object.keys(container[key]).length === 0) delete container[key];
  }
}

function sameFilterValue(currentValue, filterValue) {
  if (Array.isArray(currentValue) || Array.isArray(filterValue)) {
    if (!Array.isArray(currentValue) || !Array.isArray(filterValue))
      return false;

    const normalize = (values) => values.map(String).sort();
    return (
      JSON.stringify(normalize(currentValue)) ===
      JSON.stringify(normalize(filterValue))
    );
  }

  const normalize = (value) => (hasValue(value) ? String(value) : "");
  return normalize(currentValue) === normalize(filterValue);
}

export function getParamsAsObject(query) {
  const params = {};
  const searchParams = new URLSearchParams(query);

  searchParams.forEach((value, key) => {
    const append = key.endsWith("[]");
    setParam(params, paramPath(key), value, append);
  });

  if (typeof params.filters === "string") {
    params.filters = decodeFilterParams(params.filters);
  }

  return params;
}

function appendSearchParam(searchParams, key, value) {
  if (Array.isArray(value)) {
    value.forEach((item) => searchParams.append(`${key}[]`, item));
    return;
  }

  if (value && typeof value === "object") {
    Object.entries(value).forEach(([nestedKey, nestedValue]) => {
      appendSearchParam(searchParams, `${key}[${nestedKey}]`, nestedValue);
    });
    return;
  }

  if (value !== undefined && value !== null) searchParams.append(key, value);
}

export function serializeParams(params) {
  const searchParams = new URLSearchParams();
  Object.entries(params).forEach(([key, value]) => {
    if (key === "filters") {
      if (value && typeof value === "object" && Object.keys(value).length) {
        searchParams.append("filters", encodeFilterParams(value));
      }
      return;
    }

    appendSearchParam(searchParams, key, value);
  });
  return searchParams.toString();
}

function filterFrameName() {
  if (document.querySelector(".cm-dashboard-page")) return "dashboard_records";
  if (document.querySelector("turbo-frame#associated_records")) {
    return "associated_records";
  }
  return "index_records";
}

export function getFilteredData(
  filterType,
  filterValue,
  filterColumn = null,
  sortData = null,
) {
  const params = getParamsAsObject(window.location.search);
  params.page = "1";

  if (filterType) {
    const path = filterColumn
      ? ["filters", filterType, filterColumn]
      : ["filters", filterType];

    const currentValue = path.reduce(
      (value, key) =>
        value && typeof value === "object" ? value[key] : undefined,
      params,
    );
    if (sortData == null && sameFilterValue(currentValue, filterValue)) return;

    if (hasValue(filterValue)) {
      setParam(params, path, filterValue);
    } else {
      deleteParam(params, path);
    }

    if (hasActiveFilters(params.filters)) delete params.clear_filters;
    else params.clear_filters = "true";
  }

  if (sortData !== null && sortData !== undefined) {
    if (
      typeof sortData === "object" &&
      !Array.isArray(sortData) &&
      sortData !== null &&
      Object.keys(sortData).length > 0
    ) {
      params.sort = sortData;
    } else {
      delete params.sort;
    }
  }

  visitWithFilterParams(params);
}

export function visitWithFilterParams(params) {
  const query = serializeParams(params);
  const filterUrl = `${window.location.pathname}${query ? `?${query}` : ""}`;
  markViewChanged();
  Turbo.visit(filterUrl, { frame: filterFrameName() });
  window.history.pushState({}, "", filterUrl);
}

export default class extends Controller {
  static targets = [
    "advancedFiltersMenu",
    "advancedFiltersToggle",
    "clearButton",
    "filter",
    "filterInput",
    "filtersToggle",
    "dropdownSearch",
    "searchInput",
  ];

  connect() {
    this.initializeFilterLabels();
    this.element
      .querySelectorAll(SELECT_ALL_OPTION_SELECTOR)
      .forEach((option) => {
        const toggle = option
          .closest(".position-relative")
          ?.querySelector(FILTER_INPUT_SELECTOR);
        if (toggle) this.syncSelectAllState(toggle);
      });
    // Stimulus reads `hide.bs.menu->` as a `hide` event with a key filter, so
    // Bootstrap's namespaced events are bound directly.
    this.element.addEventListener("hide.bs.menu", this.multiSelectMenuHidden);
    this.element.addEventListener(
      "change.bs.combobox",
      this.multiSelectChanged,
    );
  }

  disconnect() {
    this.element.removeEventListener(
      "hide.bs.menu",
      this.multiSelectMenuHidden,
    );
    this.element.removeEventListener(
      "change.bs.combobox",
      this.multiSelectChanged,
    );
  }

  multiSelectToggle(event) {
    const toggle = event.target;
    if (!toggle.matches?.(FILTER_INPUT_SELECTOR)) return null;
    return toggle.dataset.filterType === "multi_select" ? toggle : null;
  }

  multiSelectMenuHidden = (event) => {
    const toggle = this.multiSelectToggle(event);
    if (toggle) this.commitWrapperFilter(toggle.parentElement, toggle);
  };

  multiSelectChanged = (event) => {
    const toggle = this.multiSelectToggle(event);
    if (toggle) this.applySelectAll(toggle, event.item);
  };

  filterChanged(event) {
    this.commitFilterInput(event.currentTarget);
  }

  commitSelectFilter(event) {
    const toggle = event.currentTarget;
    if (toggle.dataset.filterType !== "single_select") return;

    const value = toggle.value || "";
    this.syncFilterChipState(toggle, value);
    getFilteredData("single_select", value, toggle.dataset.dbColumn);
  }

  applySelectAll(toggle, item) {
    if (item?.dataset.bsValue === SELECT_ALL_VALUE) {
      const select = item.classList.contains("selected");
      item.classList.remove("selected");
      item.setAttribute("aria-selected", "false");
      toggle.nextElementSibling
        .querySelectorAll(SELECT_OPTION_SELECTOR)
        .forEach((option) => {
          if (option === item) return;
          option.classList.toggle("selected", select);
          option.setAttribute("aria-selected", String(select));
        });
    }
    this.syncSelectAllState(toggle);
  }

  syncSelectAllState(toggle) {
    const menu = toggle.nextElementSibling;
    const selectAll = menu?.querySelector(SELECT_ALL_OPTION_SELECTOR);
    if (!selectAll) return;

    const others = [
      ...menu.querySelectorAll(
        `${SELECT_OPTION_SELECTOR}:not(${SELECT_ALL_OPTION_SELECTOR})`,
      ),
    ];
    selectAll.classList.toggle(
      "all-selected",
      others.length > 0 &&
        others.every((option) => option.classList.contains("selected")),
    );
  }

  syncFilterChipState(filterInput, value) {
    this.updateSelectChipValue(filterInput);
    this.setFilterLabelState(filterInput, hasValue(value));
    filterInput
      .querySelector(".filter-chip-remove")
      ?.classList.toggle("hidden", !hasValue(value));
    this.showClearButton(value);
  }

  updateSelectChipValue(toggle) {
    const labels = [
      ...toggle.nextElementSibling.querySelectorAll(
        `${SELECT_OPTION_SELECTOR}.selected`,
      ),
    ]
      .filter(
        (option) =>
          option.dataset.bsValue && option.dataset.bsValue !== SELECT_ALL_VALUE,
      )
      .map((option) => option.textContent.trim());
    const more = labels.length > 1 ? ` + ${labels.length - 1}` : "";
    toggle.querySelector(".filter-chip-value").textContent = labels.length
      ? `${labels[0]}${more}`
      : "";
  }

  commitFilterInput(input) {
    const { filterType, dbColumn } = input.dataset;
    let filterValue;
    let displayValue;

    if (filterType === "range") {
      const rangeInputs = input
        .closest(".range-container")
        .querySelectorAll('input[type="number"]');
      const fromValue = rangeInputs[0].value;
      const toValue = rangeInputs[1].value;
      if (fromValue || toValue) {
        filterValue = `${fromValue} to ${toValue}`;
        displayValue = filterValue;
      }
    } else if (filterType === "date") {
      const dateValue = input.value;
      displayValue = dateValue;
      if (dateValue) {
        const dates = dateValue.split(" to ");
        if (dates.length !== 2) return;
        displayValue = dates
          .map((dateString) => {
            const date = new Date(dateString);
            return Number.isNaN(date.valueOf())
              ? dateString
              : date.toLocaleDateString("en-US", {
                  month: "short",
                  day: "numeric",
                  year: "numeric",
                });
          })
          .join(" to ");
      }
      filterValue =
        input.parentElement.querySelector('input[type="hidden"]')?.value ||
        dateValue;
    } else if (filterType === "string") {
      filterValue = input.value.trim();
      displayValue = filterValue;
    } else {
      filterValue = input.value;
      displayValue = filterValue;
    }

    this.updateFilterChip(input, displayValue ?? "", filterValue);
    this.showClearButton(filterValue);
    getFilteredData(filterType, filterValue, dbColumn);
  }

  applyInputFilter(event) {
    // Let footer buttons handle Enter via their own click actions instead of
    // treating it as an apply.
    if (event.type === "keydown" && event.target.closest("button")) return;
    event.preventDefault();
    const wrapper = event.currentTarget.closest(".position-relative");
    this.commitWrapperFilter(
      wrapper,
      wrapper.querySelector(FILTER_INPUT_SELECTOR),
    );
    this.closeFilterPopup(event);
  }

  applyOnPopupClose(event) {
    const filterInput = event.currentTarget;
    const wrapper = filterInput.closest(".position-relative");
    if (wrapper) this.commitWrapperFilter(wrapper, filterInput);
  }

  commitWrapperFilter(wrapper, filterInput) {
    if (filterInput.dataset.filterType === "multi_select") {
      const values = this.selectedMultiValues(wrapper);
      this.syncFilterChipState(filterInput, values);
      getFilteredData(
        filterInput.dataset.filterType,
        values,
        filterInput.dataset.dbColumn,
      );
    } else {
      const field = wrapper.querySelector(FILTER_FIELD_SELECTOR);
      if (field) this.commitFilterInput(field);
    }
  }

  restrictRangeInput(event) {
    const key = event.key;
    if (key && key.length === 1 && !/[\d.-]/.test(key)) {
      event.preventDefault();
    }
  }

  search(event) {
    event.stopPropagation();
    const searchValue = event.currentTarget.value;
    this.showClearButton(searchValue);
    getFilteredData("search", searchValue);
  }

  showFilter(event) {
    const option = event.currentTarget;
    const searchInput = this.dropdownSearchWithin(option);
    if (searchInput) {
      searchInput.value = "";
      this.filterDropdownOptions(searchInput);
    }

    const filterInput = this.filterInputTargets.find(
      (filter) =>
        filter.dataset.filterType === option.dataset.filterType &&
        filter.dataset.dbColumn === option.dataset.dbColumn,
    );
    if (!filterInput) return;

    filterInput.closest(".position-relative").classList.remove("hidden");
    // Bootstrap 6 doesn't close one menu when another is opened, so close the filters list
    // before showing the chosen filter's options.
    if (this.hasFiltersToggleTarget)
      bootstrap.Menu.getInstance(this.filtersToggleTarget)?.hide();
    // Defer until the current click finishes propagating, otherwise Bootstrap
    // and flatpickr treat it as an outside click and close the dropdown we just opened.
    setTimeout(() => filterInput.click());
  }

  searchOptions(event) {
    event.stopPropagation();
    this.filterDropdownOptions(event.currentTarget);
  }

  openAdvancedFilters() {
    this.advancedFiltersToggleTarget.classList.remove("hidden");
    this.advancedFiltersMenuTarget.classList.remove("hidden");
    this.hideFiltersDropdown();
    this.hideAndClearFilterInputs();
    this.prefillAdvancedConditions();
    setTimeout(() =>
      bootstrap.Menu.getOrCreateInstance(
        this.advancedFiltersToggleTarget,
      ).toggle(),
    );
  }

  hideFiltersDropdown() {
    const toggle = this.hasFiltersToggleTarget
      ? this.filtersToggleTarget
      : this.element.querySelector(
          ':scope > .cm-filters-v2__inner > button[data-bs-toggle="menu"]',
        );
    if (!toggle) return;

    bootstrap.Menu.getOrCreateInstance(toggle).hide();
    toggle.style.setProperty("display", "none", "important");
  }

  hideAndClearFilterInputs() {
    this.filterInputTargets.forEach((filterInput) => {
      const wrapper = filterInput.closest(".position-relative");
      if (!wrapper) return;

      wrapper.classList.add("hidden");
      this.clearFilterInput(filterInput, wrapper);
    });
  }

  clearFilterInput(filterInput, wrapper) {
    const { filterType } = filterInput.dataset;
    if (filterType === "single_select" || filterType === "multi_select") {
      filterInput.nextElementSibling
        ?.querySelectorAll(`${SELECT_OPTION_SELECTOR}.selected`)
        .forEach((option) => {
          option.classList.remove("selected");
          option.setAttribute("aria-selected", "false");
        });
      syncCombobox(filterInput);
      this.syncSelectAllState(filterInput);
      this.syncFilterChipState(filterInput, "");
      return;
    }

    wrapper.querySelector(".list-item.selected")?.classList.remove("selected");
    wrapper.querySelectorAll("input").forEach((input) => {
      input.value = "";
    });
    this.updateFilterChip(filterInput, "", "");
  }

  prefillAdvancedConditions() {
    const element =
      this.advancedFiltersToggleTarget.closest(".advanced-filters");
    const controller = this.application.getControllerForElementAndIdentifier(
      element,
      "advanced-filters",
    );
    controller?.prefillFromParams(
      getParamsAsObject(window.location.search).filters,
    );
  }

  openFilter(event) {
    const filterInput = event.currentTarget;
    if (filterInput.dataset.filterType !== "date") return;

    this.filterTargets
      .find(
        (filter) =>
          filter.dataset.filterType === filterInput.dataset.filterType &&
          filter.dataset.dbColumn === filterInput.dataset.dbColumn,
      )
      ?.click();
  }

  clearAll(event) {
    event.preventDefault();
    const params = getParamsAsObject(window.location.search);
    delete params.filters;
    delete params.page;
    this.visitWithParams({ ...params, clear_filters: "true" });
  }

  removeFilter(event) {
    event.preventDefault();
    event.stopPropagation();
    const filterChip = event.currentTarget.closest(FILTER_INPUT_SELECTOR);
    const params = getParamsAsObject(window.location.search);
    const filterParams = params.filters?.[filterChip.dataset.filterType];
    if (!filterParams || !(filterChip.dataset.dbColumn in filterParams)) return;

    delete filterParams[filterChip.dataset.dbColumn];
    if (!hasActiveFilters(params.filters)) params.clear_filters = "true";
    this.visitWithParams(params);
  }

  closeFilterPopup(event) {
    const wrapper = event.currentTarget.closest(".position-relative");
    bootstrap.Menu.getOrCreateInstance(
      wrapper.querySelector(FILTER_INPUT_SELECTOR),
    ).hide();
  }

  clearInputFilter(event) {
    event.preventDefault();
    event.currentTarget
      .closest(".position-relative")
      .querySelectorAll(FILTER_FIELD_SELECTOR)
      .forEach((input) => {
        input.value = "";
      });
  }

  selectedMultiValues(wrapper) {
    const menu = wrapper.querySelector(
      FILTER_INPUT_SELECTOR,
    )?.nextElementSibling;
    return [
      ...(menu?.querySelectorAll(`${SELECT_OPTION_SELECTOR}.selected`) ?? []),
    ]
      .map((option) => option.dataset.bsValue)
      .filter((value) => value && value !== SELECT_ALL_VALUE);
  }

  updateFilterChip(input, displayValue, filterValue) {
    const filterInput = input
      .closest(".position-relative")
      .querySelector(FILTER_INPUT_SELECTOR);
    filterInput.querySelector("span:not(.filter-name)").textContent =
      displayValue;
    filterInput
      .querySelector(".filter-chip-remove")
      .classList.toggle("hidden", !filterValue);
    this.setFilterLabelState(filterInput, hasValue(filterValue));
  }

  setFilterLabelState(filterInput, active) {
    const filterName = filterInput.querySelector(".filter-name");
    const label = filterName.textContent.replace(/\s*is\s*$/, "").trimEnd();
    filterName.textContent = active ? `${label} is ` : `${label} `;
    filterName.dataset.appended = active.toString();
  }

  initializeFilterLabels() {
    this.filterInputTargets.forEach((filterInput) => {
      const isActive = !filterInput
        .querySelector(".filter-chip-remove")
        .classList.contains("hidden");
      this.setFilterLabelState(filterInput, isActive);
    });
  }

  dropdownSearchWithin(element) {
    const scope = element.closest(".popup-inner");
    return this.dropdownSearchTargets.find((input) => scope?.contains(input));
  }

  filterDropdownOptions(searchInput) {
    const searchValue = searchInput.value.toUpperCase();
    const options = searchInput
      .closest(".popup-inner")
      ?.querySelectorAll(".list-area > *");
    options?.forEach((option) => {
      option.style.display = option.textContent
        .toUpperCase()
        .includes(searchValue)
        ? "flex"
        : "none";
    });
  }

  showClearButton(value) {
    if (hasValue(value) && this.hasClearButtonTarget) {
      this.clearButtonTarget.classList.remove("hidden");
    }
  }

  visitWithParams(params) {
    const query = serializeParams(params);
    const newUrl = `${window.location.pathname}${query ? `?${query}` : ""}`;
    markViewChanged();
    Turbo.cache.clear();
    Turbo.visit(newUrl);
  }
}
