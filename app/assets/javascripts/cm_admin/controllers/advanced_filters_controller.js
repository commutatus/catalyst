import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import flatpickr from "flatpickr";
import {
  getParamsAsObject,
  serializeParams
} from "cm_admin/controllers/filter_controller";
import { markViewChanged } from "cm_admin/utils/view_state";

const CONDITION_SELECTOR = '[data-advanced-filters-target="condition"]';
const CONNECTOR_SELECTOR = ":scope > .advanced-filters__connector";
const CONNECTOR_LABEL_SELECTOR = ".advanced-filters__connector-label";
const CONNECTOR_SELECT_SELECTOR = '[data-advanced-filters-target="connector"]';
const FIELD_SELECTOR = '[data-advanced-filters-target="field"]';
const VALUE_SELECTOR = '[data-advanced-filters-target="value"]';
const VALUE_OPTION_SELECTOR = '[data-behaviour="value-option"]';
const VALUE_CHECKBOX_SELECTOR = '[data-behaviour="value-checkbox"]';
const CHECKED_VALUE_CHECKBOX_SELECTOR = `${VALUE_CHECKBOX_SELECTOR}:checked`;
const SELECT_ALL_VALUE = "cm_select_all";
const SELECT_ALL_OPTION_SELECTOR = `${VALUE_OPTION_SELECTOR}[data-value="${SELECT_ALL_VALUE}"]`;
const VALUE_INPUT_SELECTOR = '[data-behaviour="value-input"]';
const VALUE_LABEL_SELECTOR = '[data-behaviour="value-label"]';
const VALUE_BADGE_SELECTOR = '[data-behaviour="value-badge"]';
const VALUE_CHIPS_SELECTOR = '[data-behaviour="value-chips"]';
const VALUE_DROPDOWN_SELECTOR = '[data-behaviour="value-dropdown"]';
const VALUE_TRIGGER_SELECTOR = '[data-bs-toggle="dropdown"]';
const RANGE_INPUT_SELECTOR = '[data-behaviour="range-input"]';
const DATE_PICKER_SELECTOR = "[data-date-picker]";
const OPERATOR_SELECTOR = "select.advanced-filters__operator";
const GROUP_SELECTOR = ":scope > .advanced-filters__group";
const GROUP_CONDITIONS_SELECTOR =
  ":scope > .advanced-filters__group > .advanced-filters__conditions";
const GROUP_SCOPE_SELECTOR =
  ".advanced-filters__group, .advanced-filters__body";

export default class extends Controller {
  static targets = [
    "conditions",
    "rootConditions",
    "condition",
    "conditionTemplate",
    "groupTemplate",
    "valueTemplate",
    "textValueTemplate",
    "connector",
    "toggle",
    "toggleRemove",
    "badge"
  ];
  static values = { operators: Object };

  connect() {
    this._teleportedValueMenus = new Set();
    this.element
      .querySelectorAll(DATE_PICKER_SELECTOR)
      .forEach((input) => this.initializeDateInput(input));
    this.conditionTargets.forEach((condition) =>
      this.syncConditionOperators(condition)
    );
    this.element
      .querySelectorAll(SELECT_ALL_OPTION_SELECTOR)
      .forEach((option) =>
        this.syncSelectAllOption(option.closest(VALUE_DROPDOWN_SELECTOR))
      );
    this.syncAllConnectors();
  }

  disconnect() {
    this._teleportedValueMenus.forEach((menu) => menu.remove());
    this._teleportedValueMenus.clear();
    this.element
      .querySelectorAll(DATE_PICKER_SELECTOR)
      .forEach((input) => input._flatpickr?.destroy());
    this.destroySelects(this.element);
  }

  addCondition(event) {
    this.appendTemplate(event, this.conditionTemplateTarget);
  }

  addGroup(event) {
    this.appendTemplate(event, this.groupTemplateTarget);
  }

  appendTemplate(event, template) {
    event.preventDefault();
    const element = template.content.firstElementChild.cloneNode(true);
    this.conditionsContainerFor(event.currentTarget)?.appendChild(element);
    this.initializeSelects(element);
    this.syncAllConnectors();
  }

  remove(event) {
    event.preventDefault();
    const condition = event.currentTarget.closest(CONDITION_SELECTOR);
    this.cleanupValueControls(condition);
    this.destroySelects(condition);
    condition?.remove();
    this.syncAllConnectors();
  }

  fieldChanged(event) {
    if (!event.target.matches(FIELD_SELECTOR)) return;

    const condition = event.target.closest(CONDITION_SELECTOR);
    this.syncOperatorOptions(
      condition,
      event.target.selectedOptions[0]?.dataset.filterType
    );
    const newControl = this.swapValueControl(condition, event.target.value);
    if (!newControl) return;

    if (newControl instanceof HTMLInputElement)
      newControl.readOnly = event.target.value === "";
    this.syncOperatorValueControl(condition);
    this.initializeValueControl(newControl);
  }

  operatorChanged(event) {
    if (!event.target.matches(OPERATOR_SELECTOR)) return;
    this.syncOperatorValueControl(event.target.closest(CONDITION_SELECTOR));
  }

  syncConditionOperators(condition) {
    if (condition?.querySelector(GROUP_SELECTOR)) return;

    const field = condition.querySelector(FIELD_SELECTOR);
    this.syncOperatorOptions(
      condition,
      field?.selectedOptions[0]?.dataset.filterType,
      true
    );
    this.syncOperatorValueControl(condition);
  }

  syncOperatorOptions(condition, filterType, preserve = false) {
    const select = condition?.querySelector(OPERATOR_SELECTOR);
    if (!select || !this.hasOperatorsValue) return;

    const configs =
      (filterType && this.operatorsValue[filterType]) ||
      this.operatorsValue.default ||
      [];
    if (!configs.length) return;

    const previous = select.value;
    select.tomselect?.clear(true);
    select.tomselect?.clearOptions(() => false);
    select.replaceChildren(
      ...configs.map((config) => {
        const option = new Option(config.label, config.key);
        if (config.value_mode) option.dataset.valueMode = config.value_mode;
        return option;
      })
    );
    if (preserve && configs.some((config) => String(config.key) === previous)) {
      select.value = previous;
    } else {
      const fallback =
        configs.find((config) => config.default)?.key ?? configs[0]?.key;
      if (fallback !== null) select.value = String(fallback);
    }
    select.tomselect?.sync();
    this.syncOperatorValueControl(condition);
  }

  syncOperatorValueControl(condition) {
    const operator = condition?.querySelector(OPERATOR_SELECTOR);
    const control = condition?.querySelector(VALUE_SELECTOR);
    if (!operator || !control) return;

    const mode = operator.selectedOptions[0]?.dataset.valueMode ?? "single";
    const filterType = condition
      .querySelector(FIELD_SELECTOR)
      ?.selectedOptions[0]?.dataset.filterType;
    control.hidden = mode === "none" && filterType === "string";
    this.setValueControlDisabled(control, mode === "none");
    if (mode === "none") {
      this.hideValueDropdown(control);
      this.clearValueControl(control);
    }

    const rangeInputs = control.querySelectorAll(RANGE_INPUT_SELECTOR);
    if (rangeInputs.length > 1) {
      const dual = mode === "range";
      rangeInputs[1].disabled = !dual;
      if (!dual) rangeInputs[1].value = "";
      this.syncRangeValue(control);
      this.validateRangeControl(control);
    }
  }

  setValueControlDisabled(control, disabled) {
    const elements =
      control instanceof HTMLInputElement ||
      control instanceof HTMLButtonElement
        ? [control]
        : control.querySelectorAll("input, button");
    elements.forEach((element) => {
      element.disabled = disabled;
      if (
        disabled &&
        element instanceof HTMLInputElement &&
        !["hidden", "checkbox"].includes(element.type)
      ) {
        if (element._flatpickr) element._flatpickr.clear();
        else element.value = "";
      }
    });
  }

  clearValueControl(control) {
    const input = control.querySelector(VALUE_INPUT_SELECTOR);
    if (input) input.value = "";

    const label = control.querySelector(VALUE_LABEL_SELECTOR);
    if (label) label.textContent = label.dataset.placeholder ?? "";

    const badge = control.querySelector(VALUE_BADGE_SELECTOR);
    if (badge) {
      badge.textContent = "";
      badge.classList.add("hidden");
    }

    const menu = this.valueMenuFor(control);
    menu
      ?.querySelectorAll(CHECKED_VALUE_CHECKBOX_SELECTOR)
      .forEach((checkbox) => (checkbox.checked = false));
    menu
      ?.querySelectorAll(".list-item.selected")
      .forEach((option) => option.classList.remove("selected"));

    const chips = menu?.querySelector(VALUE_CHIPS_SELECTOR);
    chips?.replaceChildren();
    chips?.classList.remove("active");
  }

  swapValueControl(condition, dbColumn) {
    const valueControl = condition?.querySelector(VALUE_SELECTOR);
    if (!valueControl) return null;

    const template =
      this.valueTemplateTargets.find(
        (valueTemplate) => valueTemplate.dataset.dbColumn === dbColumn
      ) ??
      (this.hasTextValueTemplateTarget ? this.textValueTemplateTarget : null);
    if (!template) return null;

    this.teardownValueControl(valueControl);
    const newControl = template.content.firstElementChild.cloneNode(true);
    valueControl.replaceWith(newControl);
    return newControl;
  }

  rangeValueChanged(event) {
    const control = this.valueControlFor(event.currentTarget);
    if (!control) return;

    this.syncRangeValue(control);
    if (control.querySelector(`${RANGE_INPUT_SELECTOR}.is-invalid`))
      this.validateRangeControl(control);
  }

  restrictRangeValue(event) {
    const key = event.key;
    if (key && key.length === 1 && !/[\d.-]/.test(key)) event.preventDefault();
  }

  syncRangeValue(control) {
    const inputs = control.querySelectorAll(RANGE_INPUT_SELECTOR);
    const from = inputs[0]?.value ?? "";
    const to = inputs[1]?.value ?? "";
    const dual = inputs.length > 1 && !inputs[1].disabled;

    control.querySelector(VALUE_INPUT_SELECTOR).value = dual
      ? from !== "" || to !== ""
        ? `${from} to ${to}`
        : ""
      : from;
  }

  validateRangeControls() {
    if (!this.hasRootConditionsTarget) return true;

    return Array.from(
      this.rootConditionsTarget.querySelectorAll(VALUE_SELECTOR)
    )
      .map((control) => this.validateRangeControl(control, true))
      .every(Boolean);
  }

  validateRangeControl(control, report = false) {
    const inputs = control.querySelectorAll(RANGE_INPUT_SELECTOR);
    if (inputs.length < 2 || inputs[1].disabled) {
      inputs.forEach((input) => {
        input.classList.remove("is-invalid");
        input.setCustomValidity("");
      });
      return true;
    }

    const [from, to] = inputs;
    const fromValue = from.value.trim();
    const toValue = to.value.trim();
    let invalidInput = null;
    let message = "";

    if (fromValue === "" && toValue !== "") {
      invalidInput = from;
      message = "Enter a min value";
    } else if (fromValue !== "" && toValue === "") {
      invalidInput = to;
      message = "Enter a max value";
    } else if (fromValue !== "" && toValue !== "") {
      if (Number(toValue) <= Number(fromValue)) {
        invalidInput = to;
        message = "Max should be greater than min";
      }
    }

    [from, to].forEach((input) => {
      input.classList.toggle("is-invalid", input === invalidInput);
      input.setCustomValidity(input === invalidInput ? message : "");
    });
    if (invalidInput && report) invalidInput.reportValidity();
    return !invalidInput;
  }

  initializeValueControl(control) {
    const dateInput = control.querySelector(DATE_PICKER_SELECTOR);
    if (!dateInput) return;

    this.initializeDateInput(dateInput);
    dateInput._flatpickr?.open();
  }

  initializeDateInput(input) {
    if (input._flatpickr) return;

    const fp = flatpickr(input, {
      mode: "range",
      allowInput: true,
      altInput: true,
      altInputClass: "form-control form-control-sm",
      altFormat: "M j, Y",
      dateFormat: "Y-m-d"
    });
    const ariaLabel = input.getAttribute("aria-label");
    if (ariaLabel) fp.altInput.setAttribute("aria-label", ariaLabel);
    fp.calendarContainer.addEventListener("click", (e) => e.stopPropagation());
    fp.calendarContainer.addEventListener("keyup", (e) => e.stopPropagation());
  }

  selectValueOption(event) {
    const option = event.currentTarget;
    const control = this.valueControlFor(option);
    if (!control) return;

    if (control.dataset.filterType === "multi_select") {
      const checkbox = option.querySelector(VALUE_CHECKBOX_SELECTOR);
      if (!event.target.closest(VALUE_CHECKBOX_SELECTOR))
        checkbox.checked = !checkbox.checked;
      this.syncSelectAllOption(this.valueMenuFor(control), option);
      this.syncValueControl(control);
      this.clearValueSearch(control);
      return;
    }

    this.valueMenuFor(control)
      ?.querySelector(".list-item.selected")
      ?.classList.remove("selected");
    option.classList.add("selected");
    control.querySelector(VALUE_INPUT_SELECTOR).value = option.dataset.value;
    control.querySelector(VALUE_LABEL_SELECTOR).textContent =
      option.textContent.trim();
    this.clearValueSearch(control);
  }

  removeValueChip(event) {
    event.preventDefault();
    event.stopPropagation();
    const control = this.valueControlFor(event.currentTarget);
    if (!control) return;

    const chipText = event.currentTarget
      .closest(".chip")
      ?.querySelector("span")
      ?.textContent.trim();
    const option = Array.from(
      this.valueMenuFor(control)?.querySelectorAll(VALUE_OPTION_SELECTOR) ?? []
    ).find((el) => el.textContent.trim() === chipText);
    if (option) option.querySelector(VALUE_CHECKBOX_SELECTOR).checked = false;
    this.syncValueControl(control);
  }

  clearValueOptions(event) {
    event.preventDefault();
    const control = this.valueControlFor(event.currentTarget);
    if (!control) return;

    this.valueMenuFor(control)
      ?.querySelectorAll(CHECKED_VALUE_CHECKBOX_SELECTOR)
      .forEach((checkbox) => (checkbox.checked = false));
    this.syncValueControl(control);
  }

  closeValueDropdown(event) {
    const control = this.valueControlFor(event.currentTarget);
    if (control) this.hideValueDropdown(control);
  }

  searchValueOptions(event) {
    event.stopPropagation();
    this.filterValueOptions(event.currentTarget);
  }

  filterValueOptions(searchInput) {
    const searchValue = searchInput.value.toUpperCase();
    searchInput
      .closest(".popup-inner")
      ?.querySelectorAll(".list-area > *")
      .forEach((option) => {
        option.style.display = option.textContent
          .toUpperCase()
          .includes(searchValue)
          ? "flex"
          : "none";
      });
  }

  clearValueSearch(control) {
    const searchInput =
      this.valueMenuFor(control)?.querySelector(".search-area input");
    if (!searchInput) return;
    searchInput.value = "";
    this.filterValueOptions(searchInput);
  }

  syncSelectAllOption(menu, changedOption = null) {
    const selectAllOption = menu?.querySelector(SELECT_ALL_OPTION_SELECTOR);
    if (!selectAllOption) return;

    const selectAllCheckbox = selectAllOption.querySelector(
      VALUE_CHECKBOX_SELECTOR
    );
    const optionCheckboxes = Array.from(
      menu.querySelectorAll(VALUE_OPTION_SELECTOR)
    )
      .filter((option) => option !== selectAllOption)
      .map((option) => option.querySelector(VALUE_CHECKBOX_SELECTOR));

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

  syncValueControl(control) {
    const menu = this.valueMenuFor(control);
    this.syncSelectAllOption(menu);
    const checked = Array.from(
      menu?.querySelectorAll(CHECKED_VALUE_CHECKBOX_SELECTOR) ?? []
    ).filter((checkbox) => checkbox.value !== SELECT_ALL_VALUE);
    const selectedTexts = checked.map((checkbox) =>
      checkbox.closest(VALUE_OPTION_SELECTOR).textContent.trim()
    );

    const chipsArea = menu?.querySelector(VALUE_CHIPS_SELECTOR);
    chipsArea?.replaceChildren(
      ...checked.map((checkbox) => {
        const chip = document.createElement("div");
        chip.className = "chip";
        const label = document.createElement("span");
        label.textContent = checkbox
          .closest(VALUE_OPTION_SELECTOR)
          .textContent.trim();
        const remove = document.createElement("span");
        remove.dataset.behaviour = "selected-chip";
        remove.dataset.action = "click->advanced-filters#removeValueChip";
        remove.innerHTML = '<i class="fa fa-times"></i>';
        chip.append(label, remove);
        return chip;
      })
    );
    chipsArea?.classList.toggle("active", checked.length > 0);

    control.querySelector(VALUE_INPUT_SELECTOR).value = checked
      .map((checkbox) => checkbox.value)
      .join(",");

    const label = control.querySelector(VALUE_LABEL_SELECTOR);
    label.textContent = selectedTexts.length
      ? selectedTexts[0]
      : label.dataset.placeholder;

    const badge = control.querySelector(VALUE_BADGE_SELECTOR);
    if (badge) {
      badge.textContent = `+ ${selectedTexts.length - 1}`;
      badge.classList.toggle("hidden", selectedTexts.length <= 1);
    }
  }

  hideValueDropdown(control) {
    const trigger = control.querySelector(VALUE_TRIGGER_SELECTOR);
    if (trigger) bootstrap.Dropdown.getInstance(trigger)?.hide();
  }

  teleportValueDropdown(event) {
    const control = event.target.closest(VALUE_SELECTOR);
    const menu = this.valueMenuFor(control);
    if (!control || !menu) return;

    menu.style.minWidth = `${control.offsetWidth}px`;
    menu._valueControl = control;
    control._valueMenu = menu;
    this._teleportedValueMenus.add(menu);
    this.element.querySelector(".advanced-filters__menu")?.appendChild(menu);
  }

  restoreValueDropdown(event) {
    const control = event.target.closest(VALUE_SELECTOR);
    if (!control) {
      if (this.hasToggleTarget && event.target === this.toggleTarget)
        this.hideTeleportedValueMenus();
      return;
    }

    const menu = control._valueMenu;
    if (!menu) return;

    control.appendChild(menu);
    menu.style.minWidth = "";
    delete control._valueMenu;
    delete menu._valueControl;
    this._teleportedValueMenus.delete(menu);
  }

  hideTeleportedValueMenus() {
    this._teleportedValueMenus.forEach((menu) => {
      const trigger = menu._valueControl?.querySelector(VALUE_TRIGGER_SELECTOR);
      if (trigger) bootstrap.Dropdown.getInstance(trigger)?.hide();
    });
  }

  valueControlFor(element) {
    return (
      element.closest(VALUE_SELECTOR) ??
      element.closest(VALUE_DROPDOWN_SELECTOR)?._valueControl ??
      null
    );
  }

  valueMenuFor(control) {
    return (
      control?._valueMenu ?? control?.querySelector(VALUE_DROPDOWN_SELECTOR)
    );
  }

  removeValueMenu(control) {
    const menu = control?._valueMenu;
    if (!menu) return;
    menu.remove();
    this._teleportedValueMenus.delete(menu);
    delete control._valueMenu;
    delete menu._valueControl;
  }

  teardownValueControl(control) {
    this.removeValueMenu(control);
    control?.querySelector(DATE_PICKER_SELECTOR)?._flatpickr?.destroy();
  }

  cleanupValueControls(scope) {
    scope
      ?.querySelectorAll(VALUE_SELECTOR)
      .forEach((control) => this.teardownValueControl(control));
  }

  destroySelects(scope) {
    scope
      ?.querySelectorAll(".tom-select")
      .forEach((el) => el.tomselect?.destroy());
  }

  connectorChanged(event) {
    if (!event.target.matches(CONNECTOR_SELECT_SELECTOR)) return;

    const container = event.target.closest(CONDITION_SELECTOR)?.parentElement;
    if (!container) return;

    container.dataset.conjunction = event.target.value;
    this.syncConnectors(container);
  }

  clear(event) {
    event.preventDefault();
    if (!this.hasRootConditionsTarget) return;

    this.cleanupValueControls(this.rootConditionsTarget);
    this.destroySelects(this.rootConditionsTarget);
    const condition =
      this.conditionTemplateTarget.content.firstElementChild.cloneNode(true);
    this.rootConditionsTarget.replaceChildren(condition);
    this.initializeSelects(condition);
    delete this.rootConditionsTarget.dataset.conjunction;
    this.syncAllConnectors();
  }

  initializeSelects(element) {
    if (!window.cmSelect) return;
    element.querySelectorAll(".tom-select").forEach((el) => {
      if (!el.tomselect) window.cmSelect(el);
    });
  }

  prefillFromParams(filters = {}) {
    if (!this.hasRootConditionsTarget || filters?.advanced) return;

    const entries = [];
    ["single_select", "multi_select", "range", "date", "string"].forEach((filterType) => {
      Object.entries(filters[filterType] ?? {}).forEach(([column, value]) => {
        entries.push({ filterType, column, value });
      });
    });
    if (!entries.length) return;

    this.cleanupValueControls(this.rootConditionsTarget);
    this.destroySelects(this.rootConditionsTarget);
    this.rootConditionsTarget.replaceChildren();
    this.rootConditionsTarget.dataset.conjunction = "and";

    entries.forEach(({ filterType, column, value }) => {
      const condition =
        this.conditionTemplateTarget.content.firstElementChild.cloneNode(true);
      this.rootConditionsTarget.appendChild(condition);

      const field = condition.querySelector(FIELD_SELECTOR);
      field.value = column;
      this.initializeSelects(condition);
      this.syncOperatorOptions(condition, filterType);

      const control = this.swapValueControl(condition, column);
      const dateInput = control?.querySelector(DATE_PICKER_SELECTOR);
      if (dateInput) this.initializeDateInput(dateInput);
      this.setConditionValue(condition, filterType, value);
      this.syncOperatorValueControl(condition);
    });

    this.syncAllConnectors();
  }

  setConditionValue(condition, filterType, value) {
    const control = condition.querySelector(VALUE_SELECTOR);
    if (!control) return;

    if (control instanceof HTMLInputElement) {
      control.readOnly = false;
      control.value = value ?? "";
      return;
    }

    if (filterType === "range") {
      const [from = "", to = ""] = String(value).split(" to ");
      const inputs = control.querySelectorAll(RANGE_INPUT_SELECTOR);
      if (inputs[0]) inputs[0].value = from;
      if (inputs[1]) inputs[1].value = to;
      this.syncRangeValue(control);
      return;
    }

    if (filterType === "date") {
      const input = control.querySelector(VALUE_INPUT_SELECTOR);
      const dates = String(value).split(" to ").filter(Boolean);
      if (input?._flatpickr) input._flatpickr.setDate(dates);
      else if (input) input.value = value;
      return;
    }

    const selected = new Set(
      (Array.isArray(value) ? value : [value]).map(String)
    );
    const menu = this.valueMenuFor(control);

    if (filterType === "multi_select") {
      menu?.querySelectorAll(VALUE_OPTION_SELECTOR).forEach((option) => {
        option.querySelector(VALUE_CHECKBOX_SELECTOR).checked = selected.has(
          option.dataset.value
        );
      });
      this.syncValueControl(control);
      return;
    }

    const option = Array.from(
      menu?.querySelectorAll(VALUE_OPTION_SELECTOR) ?? []
    ).find((el) => selected.has(el.dataset.value));
    if (!option) return;

    menu.querySelector(".list-item.selected")?.classList.remove("selected");
    option.classList.add("selected");
    control.querySelector(VALUE_INPUT_SELECTOR).value = option.dataset.value;
    control.querySelector(VALUE_LABEL_SELECTOR).textContent =
      option.textContent.trim();
  }

  apply(event) {
    event.preventDefault();
    if (!this.validateRangeControls()) return;

    bootstrap.Dropdown.getOrCreateInstance(this.toggleTarget).hide();
  }

  applyOnClose(event) {
    if (event.target !== this.toggleTarget) return;
    if (!this.validateRangeControls()) {
      event.preventDefault();
      return;
    }

    const params = getParamsAsObject(window.location.search);
    params.page = "1";

    const advanced = this.hasRootConditionsTarget
      ? this.serializeConditions(this.rootConditionsTarget)
      : [];
    this.syncToggleState(advanced);
    const filters = {};
    if (params.filters?.search) filters.search = params.filters.search;
    if (advanced.length) filters.advanced = advanced;

    if (Object.keys(filters).length) {
      params.filters = filters;
      delete params.clear_filters;
    } else {
      delete params.filters;
      params.clear_filters = "true";
    }

    const query = serializeParams(params);
    markViewChanged();
    Turbo.visit(`${window.location.pathname}${query ? `?${query}` : ""}`);
  }

  syncToggleState(advanced) {
    this.toggleTarget.classList.toggle("hidden", advanced.length === 0);
    if (this.hasToggleRemoveTarget)
      this.toggleRemoveTarget.classList.toggle("hidden", advanced.length === 0);
    if (this.hasBadgeTarget) {
      this.badgeTarget.textContent = advanced.length;
      this.badgeTarget.classList.toggle("hidden", advanced.length === 0);
    }
  }

  removeAdvancedFilters(event) {
    event.preventDefault();
    event.stopPropagation();

    const params = getParamsAsObject(window.location.search);
    if (!params.filters?.advanced) return;

    delete params.filters.advanced;
    params.page = "1";
    if (Object.keys(params.filters).length) {
      delete params.clear_filters;
    } else {
      delete params.filters;
      params.clear_filters = "true";
    }

    const query = serializeParams(params);
    const url = `${window.location.pathname}${query ? `?${query}` : ""}`;
    markViewChanged();
    Turbo.cache.clear();
    Turbo.visit(url);
  }

  serializeConditions(container) {
    if (!container) return [];
    const conjunction = this.conjunctionFor(container);

    return this.conditionRows(container)
      .map((row) => this.serializeCondition(row, conjunction))
      .filter(Boolean);
  }

  serializeCondition(row, conjunction) {
    if (row.querySelector(GROUP_SELECTOR)) {
      const value = this.serializeConditions(
        row.querySelector(GROUP_CONDITIONS_SELECTOR)
      );
      if (!value.length) return null;

      return {
        filter_name: null,
        filter_type: "group",
        operator: conjunction,
        value
      };
    }

    const field = row.querySelector(FIELD_SELECTOR);
    if (!field?.value) return null;

    const control = row.querySelector(VALUE_SELECTOR);
    const filterType =
      field.selectedOptions[0]?.dataset.filterType ??
      control?.dataset.filterType;
    const operator = row.querySelector(OPERATOR_SELECTOR);
    const valueless =
      operator?.selectedOptions[0]?.dataset.valueMode === "none";
    const value = valueless ? null : this.conditionValue(control, filterType);
    if (!valueless && (value === "" || (Array.isArray(value) && !value.length)))
      return null;

    return {
      filter_name: field.value,
      filter_type: filterType,
      operator: conjunction,
      condition: operator?.value,
      value
    };
  }

  conditionValue(control, filterType) {
    const input =
      control instanceof HTMLInputElement
        ? control
        : control?.querySelector(VALUE_INPUT_SELECTOR);
    const raw = input?.value.trim() ?? "";
    if (filterType !== "multi_select") return raw;

    return raw
      .split(",")
      .map((value) => value.trim())
      .filter(Boolean)
      .map((value) => {
        const number = Number(value);
        return Number.isNaN(number) ? value : number;
      });
  }

  conditionsContainerFor(element) {
    return element
      .closest(GROUP_SCOPE_SELECTOR)
      ?.querySelector(":scope > .advanced-filters__conditions");
  }

  conditionRows(container) {
    return Array.from(container.children).filter((element) =>
      element.matches(CONDITION_SELECTOR)
    );
  }

  conjunctionFor(container) {
    return container.dataset.conjunction === "or" ? "or" : "and";
  }

  syncAllConnectors() {
    this.conditionsTargets.forEach((container) =>
      this.syncConnectors(container)
    );
  }

  syncConnectors(container) {
    const rows = this.conditionRows(container);
    const conjunction = this.conjunctionFor(container);
    const conjunctionText = conjunction === "or" ? "Or" : "And";

    rows.forEach((row, index) => {
      const connector = row.querySelector(CONNECTOR_SELECTOR);
      const label = connector?.querySelector(CONNECTOR_LABEL_SELECTOR);
      const select = connector?.querySelector(CONNECTOR_SELECT_SELECTOR);
      if (!label || !select) return;

      select.value = conjunction;

      select.hidden = index !== 1;

      if (index === 1) {
        label.classList.add("d-none");
      } else {
        label.textContent = index === 0 ? "Where" : conjunctionText;
        label.classList.remove("d-none");
      }
    });
  }
}
