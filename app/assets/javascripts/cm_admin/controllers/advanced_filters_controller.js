import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import flatpickr from "flatpickr";
import {
  getParamsAsObject,
  visitWithFilterParams
} from "cm_admin/controllers/filter_controller";

const CONDITION_SELECTOR = '[data-advanced-filters-target="condition"]';
const CONNECTOR_SELECTOR = ":scope > .advanced-filters__connector";
const CONNECTOR_LABEL_SELECTOR = ".advanced-filters__connector-label";
const CONNECTOR_SELECT_SELECTOR = '[data-advanced-filters-target="connector"]';
const FIELD_SELECTOR = '[data-advanced-filters-target="field"]';
const VALUE_SELECTOR = '[data-advanced-filters-target="value"]';
const VALUE_OPTION_SELECTOR = '[data-behaviour="value-option"]';
const VALUE_CHECKBOX_SELECTOR = '[data-behaviour="value-checkbox"]';
const VALUE_INPUT_SELECTOR = '[data-behaviour="value-input"]';
const VALUE_LABEL_SELECTOR = '[data-behaviour="value-label"]';
const VALUE_BADGE_SELECTOR = '[data-behaviour="value-badge"]';
const VALUE_CHIPS_SELECTOR = '[data-behaviour="value-chips"]';
const VALUE_DROPDOWN_SELECTOR = '[data-behaviour="value-dropdown"]';
const VALUE_TRIGGER_SELECTOR = '[data-bs-toggle="dropdown"]';
const RANGE_INPUT_SELECTOR = '[data-behaviour="range-input"]';
const DATE_PICKER_SELECTOR = "[data-date-picker]";
const OPERATOR_SELECTOR = ".advanced-filters__operator";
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
    "toggle"
  ];

  connect() {
    this._teleportedValueMenus = new Set();
    this.syncAllConnectors();
  }

  disconnect() {
    this._teleportedValueMenus.forEach((menu) => menu.remove());
    this._teleportedValueMenus.clear();
    this.element
      .querySelectorAll(DATE_PICKER_SELECTOR)
      .forEach((input) => input._flatpickr?.destroy());
  }

  addCondition(event) {
    event.preventDefault();
    const condition =
      this.conditionTemplateTarget.content.firstElementChild.cloneNode(true);
    this.conditionsContainerFor(event.currentTarget)?.appendChild(condition);
    this.initializeSelects(condition);
    this.syncAllConnectors();
  }

  addGroup(event) {
    event.preventDefault();
    const group =
      this.groupTemplateTarget.content.firstElementChild.cloneNode(true);
    this.conditionsContainerFor(event.currentTarget)?.appendChild(group);
    this.initializeSelects(group);
    this.syncAllConnectors();
  }

  remove(event) {
    event.preventDefault();
    const condition = event.currentTarget.closest(CONDITION_SELECTOR);
    this.cleanupValueControls(condition);
    condition?.remove();
    this.syncAllConnectors();
  }

  fieldChanged(event) {
    if (!event.target.matches(FIELD_SELECTOR)) return;

    const condition = event.target.closest(CONDITION_SELECTOR);
    const valueControl = condition?.querySelector(VALUE_SELECTOR);
    if (!valueControl) return;

    const template =
      this.valueTemplateTargets.find(
        (valueTemplate) => valueTemplate.dataset.dbColumn === event.target.value
      ) ??
      (this.hasTextValueTemplateTarget ? this.textValueTemplateTarget : null);
    if (!template) return;

    this.teardownValueControl(valueControl);
    const newControl = template.content.firstElementChild.cloneNode(true);
    valueControl.replaceWith(newControl);
    if (newControl instanceof HTMLInputElement)
      newControl.readOnly = event.target.value === "";
    this.initializeValueControl(newControl);
  }

  rangeValueChanged(event) {
    const control = this.valueControlFor(event.currentTarget);
    if (control) this.syncRangeValue(control);
  }

  restrictRangeValue(event) {
    const key = event.key;
    if (key && key.length === 1 && !/[\d.-]/.test(key)) event.preventDefault();
  }

  syncRangeValue(control) {
    const inputs = control.querySelectorAll(RANGE_INPUT_SELECTOR);
    const from = inputs[0]?.value ?? "";
    const to = inputs[1]?.value ?? "";

    control.querySelector(VALUE_INPUT_SELECTOR).value =
      from !== "" || to !== "" ? `${from} to ${to}` : "";
  }

  initializeValueControl(control) {
    const dateInput = control.querySelector(DATE_PICKER_SELECTOR);
    if (!dateInput || dateInput._flatpickr) return;

    const fp = flatpickr(dateInput, { mode: "range", allowInput: true });
    fp.calendarContainer.addEventListener("click", (e) => e.stopPropagation());
    fp.calendarContainer.addEventListener("keyup", (e) => e.stopPropagation());
    fp.open();
  }

  selectValueOption(event) {
    const option = event.currentTarget;
    const control = this.valueControlFor(option);
    if (!control) return;

    if (control.dataset.filterType === "multi_select") {
      const checkbox = option.querySelector(VALUE_CHECKBOX_SELECTOR);
      if (!event.target.closest(VALUE_CHECKBOX_SELECTOR))
        checkbox.checked = !checkbox.checked;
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
      ?.querySelectorAll(`${VALUE_CHECKBOX_SELECTOR}:checked`)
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

  syncValueControl(control) {
    const menu = this.valueMenuFor(control);
    const checked = Array.from(
      menu?.querySelectorAll(`${VALUE_CHECKBOX_SELECTOR}:checked`) ?? []
    );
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
    if (trigger) bootstrap.Dropdown.getOrCreateInstance(trigger).hide();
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

  apply(event) {
    event.preventDefault();
    bootstrap.Dropdown.getOrCreateInstance(this.toggleTarget).hide();

    const params = getParamsAsObject(window.location.search);
    params.page = "1";

    const advanced = this.hasRootConditionsTarget
      ? this.serializeConditions(this.rootConditionsTarget)
      : [];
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

    visitWithFilterParams(params);
  }

  serializeConditions(container) {
    if (!container) return [];
    const conjunction = container.dataset.conjunction === "or" ? "or" : "and";

    return Array.from(container.children)
      .filter((row) => row.matches(CONDITION_SELECTOR))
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
    const value = this.conditionValue(control, filterType);
    if (value === "" || (Array.isArray(value) && !value.length)) return null;

    return {
      filter_name: field.value,
      filter_type: filterType,
      operator: conjunction,
      condition: row.querySelector(OPERATOR_SELECTOR)?.value,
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

  syncAllConnectors() {
    this.conditionsTargets.forEach((container) =>
      this.syncConnectors(container)
    );
  }

  syncConnectors(container) {
    const rows = Array.from(container.children).filter((element) =>
      element.matches(CONDITION_SELECTOR)
    );
    const conjunction = container.dataset.conjunction === "or" ? "or" : "and";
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
