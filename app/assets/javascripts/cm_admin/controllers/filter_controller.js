import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import {
  decodeFilterParams,
  encodeFilterParams,
} from "cm_admin/utils/filter_params";
import { markViewChanged } from "cm_admin/utils/view_state";

const FILTER_INPUT_SELECTOR = '[data-filter-target="filterInput"]';
const FILTER_FIELD_SELECTOR = '[data-filter-target="filter"]';
const SELECT_OPTION_SELECTOR = '[data-behaviour="select-option"]';
const CHECKBOX_SELECTOR = '[data-behaviour="multi-select-filter-checkbox"]';
const CHIPS_AREA_SELECTOR = '[data-filter-target="chipsArea"]';
const SELECT_ALL_VALUE = "cm_select_all";
const SELECT_ALL_OPTION_SELECTOR = `${SELECT_OPTION_SELECTOR}[data-value="${SELECT_ALL_VALUE}"]`;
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
    "chipsArea",
    "filter",
    "filterInput",
    "filtersToggle",
    "dropdownSearch",
    "searchInput",
  ];

  connect() {
    this.initializeFilterLabels();
    this.chipsAreaTargets.forEach((chipsArea) => {
      chipsArea.classList.add("active");
    });
    this.element
      .querySelectorAll(SELECT_ALL_OPTION_SELECTOR)
      .forEach((option) =>
        this.syncSelectAll(option.closest(".position-relative")),
      );
  }

  filterChanged(event) {
    this.commitFilterInput(event.currentTarget);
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
      // The datepicker keeps the "YYYY-MM-DD to YYYY-MM-DD" value in a hidden sibling input.
      filterValue =
        input.parentElement.querySelector('input[type="hidden"]')?.value ||
        input.value;
      displayValue = filterValue;
      if (filterValue) {
        const dates = filterValue.split(" to ");
        if (dates.length !== 2) return;
        displayValue = dates
          .map((dateString) => {
            const [year, month, day] = dateString.split("-").map(Number);
            const date = new Date(year, month - 1, day);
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
      this.updateMultiSelectDisplay(wrapper, values);
      this.showClearButton(values);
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

    filterInput.parentElement.classList.remove("hidden");
    // Bootstrap 6 doesn't close one menu when another is opened, so close the filters list
    // before showing the chosen filter's options.
    if (this.hasFiltersToggleTarget)
      bootstrap.Menu.getInstance(this.filtersToggleTarget)?.hide();
    // Defer until the current click finishes propagating, otherwise Bootstrap
    // and the datepicker treat it as an outside click and close the dropdown we just opened.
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
    if (filterInput.dataset.filterType === "multi_select") {
      wrapper
        .querySelectorAll(
          `${SELECT_OPTION_SELECTOR} ${CHECKBOX_SELECTOR}:checked`,
        )
        .forEach((checkbox) => (checkbox.checked = false));
      wrapper
        .querySelectorAll(`${CHIPS_AREA_SELECTOR} .chip`)
        .forEach((chip) => chip.remove());
      this.updateMultiSelectDisplay(wrapper, []);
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

  selectOption(event) {
    const option = event.currentTarget;
    const { filterType, value } = option.dataset;

    if (filterType === "single_select") {
      event.preventDefault();
      this.selectSingleOption(option, value);
    } else if (filterType === "multi_select") {
      this.selectMultiOption(event, option);
    }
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

  removeSelectedValue(event) {
    event.preventDefault();
    event.stopPropagation();
    const selectedChip = event.currentTarget.closest(".chip");
    const wrapper = selectedChip.closest(".position-relative");
    const selectedText = selectedChip.querySelector("span")?.textContent.trim();
    const option = Array.from(
      wrapper.querySelectorAll(SELECT_OPTION_SELECTOR),
    ).find((candidate) => candidate.textContent.trim() === selectedText);
    if (option) {
      option.querySelector(CHECKBOX_SELECTOR).checked = false;
      this.syncSelectAll(wrapper, option);
    }
    this.renderMultiSelectChips(wrapper);
    this.updateMultiSelectPopupState(wrapper);
  }

  clearMultiSelect(event) {
    event.preventDefault();
    const wrapper = event.currentTarget.closest(".position-relative");
    wrapper
      .querySelectorAll(`${CHECKBOX_SELECTOR}:checked`)
      .forEach((checkbox) => {
        checkbox.checked = false;
      });
    wrapper
      .querySelectorAll(`${CHIPS_AREA_SELECTOR} .chip`)
      .forEach((chip) => chip.remove());
    this.updateMultiSelectPopupState(wrapper);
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

  selectSingleOption(option, filterValue) {
    const wrapper = option.closest(".position-relative");
    wrapper.querySelector(".list-item.selected")?.classList.remove("selected");
    option.classList.add("selected");

    const filterInput = wrapper.querySelector(FILTER_INPUT_SELECTOR);
    filterInput.querySelector("span:not(.filter-name)").textContent =
      option.textContent.trim();
    filterInput.querySelector(".filter-chip-remove").classList.remove("hidden");
    this.clearDropdownSearch(option);
    this.setFilterLabelState(filterInput, true);
    this.showClearButton(filterValue);
    getFilteredData("single_select", filterValue, filterInput.dataset.dbColumn);
  }

  selectMultiOption(event, option) {
    const wrapper = option.closest(".position-relative");
    const checkbox = option.querySelector(CHECKBOX_SELECTOR);
    if (!event.target.closest(CHECKBOX_SELECTOR))
      checkbox.checked = !checkbox.checked;

    this.syncSelectAll(wrapper, option);
    this.renderMultiSelectChips(wrapper);
    this.updateMultiSelectPopupState(wrapper);
    this.clearDropdownSearch(option);
  }

  syncSelectAll(wrapper, changedOption = null) {
    const selectAllOption = wrapper.querySelector(SELECT_ALL_OPTION_SELECTOR);
    if (!selectAllOption) return;

    const selectAllCheckbox = selectAllOption.querySelector(CHECKBOX_SELECTOR);
    const optionCheckboxes = Array.from(
      wrapper.querySelectorAll(SELECT_OPTION_SELECTOR),
    )
      .filter((option) => option !== selectAllOption)
      .map((option) => option.querySelector(CHECKBOX_SELECTOR));

    if (changedOption === selectAllOption) {
      optionCheckboxes.forEach((checkbox) => {
        checkbox.checked = selectAllCheckbox.checked;
      });
    } else {
      selectAllCheckbox.checked =
        optionCheckboxes.length > 0 &&
        optionCheckboxes.every((checkbox) => checkbox.checked);
    }
  }

  selectedMultiOptions(wrapper) {
    return Array.from(
      wrapper.querySelectorAll(
        `${SELECT_OPTION_SELECTOR} ${CHECKBOX_SELECTOR}:checked`,
      ),
    )
      .map((checkbox) => checkbox.closest(SELECT_OPTION_SELECTOR))
      .filter((option) => option.dataset.value !== SELECT_ALL_VALUE);
  }

  renderMultiSelectChips(wrapper) {
    const chipsArea = wrapper.querySelector(CHIPS_AREA_SELECTOR);
    chipsArea.querySelectorAll(".chip").forEach((chip) => chip.remove());
    this.selectedMultiOptions(wrapper).forEach((option) => {
      const chip = document.createElement("div");
      chip.className = "chip";
      const label = document.createElement("span");
      label.textContent = option.textContent.trim();
      const remove = document.createElement("span");
      remove.dataset.behaviour = "selected-chip";
      remove.dataset.action = "click->filter#removeSelectedValue";
      remove.innerHTML = '<i class="fa fa-times"></i>';
      chip.append(label, remove);
      chipsArea.append(chip);
    });
  }

  selectedMultiValues(wrapper) {
    return this.selectedMultiOptions(wrapper).map(
      (option) => option.dataset.value,
    );
  }

  updateMultiSelectPopupState(wrapper) {
    const hasValues = this.selectedMultiValues(wrapper).length > 0;
    wrapper
      .querySelector(CHIPS_AREA_SELECTOR)
      .classList.toggle("active", hasValues);
    wrapper
      .querySelector(".popup-footer")
      ?.classList.toggle("active", hasValues);
  }

  updateMultiSelectDisplay(wrapper, values) {
    const selectedOptions = this.selectedMultiOptions(wrapper).map((option) =>
      option.textContent.trim(),
    );
    const filterInput = wrapper.querySelector(FILTER_INPUT_SELECTOR);
    const display = selectedOptions.length
      ? `${selectedOptions[0]}${selectedOptions.length > 1 ? ` + ${selectedOptions.length - 1}` : ""}`
      : "";

    filterInput.querySelector("span:not(.filter-name)").textContent = display;
    filterInput
      .querySelector(".filter-chip-remove")
      .classList.toggle("hidden", values.length === 0);
    wrapper
      .querySelector(CHIPS_AREA_SELECTOR)
      .classList.toggle("active", values.length > 0);
    wrapper
      .querySelector(".popup-footer")
      ?.classList.toggle("active", values.length > 0);
    this.setFilterLabelState(filterInput, values.length > 0);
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

  clearDropdownSearch(option) {
    const searchInput = this.dropdownSearchWithin(option);
    if (!searchInput) return;

    searchInput.value = "";
    this.filterDropdownOptions(searchInput);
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
