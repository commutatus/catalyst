import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

import {
  fetchOptionsUrl,
  siblingFilterValues,
} from "catalyst/utils/fetch_options";

// Bootstrap 6's Combobox builds its Menu without forwarding `strategy`, so the
// `data-bs-strategy` rendered on the toggle is ignored and the menu stays
// position:absolute inside `overflow` ancestors (nested-form rows, scrollable
// panels). The attribute already lands in the combobox's config; pass it on.
const DUPLICATE_INSTANCE_ERROR =
  "Bootstrap doesn't allow more than one instance per element";
const originalCreateMenuInstance =
  bootstrap.Combobox.prototype._createMenuInstance;
bootstrap.Combobox.prototype._createMenuInstance = function () {
  const logError = console.error;
  console.error = (...args) => {
    if (!String(args[0]).startsWith(DUPLICATE_INSTANCE_ERROR)) {
      logError.apply(console, args);
    }
  };
  try {
    originalCreateMenuInstance.call(this);
  } finally {
    console.error = logError;
  }
  if (this._config.strategy) {
    this._menuInstance._config.strategy = this._config.strategy;
  }
};

const SELECT_ALL_VALUE = "ct_select_all";

// A combobox has no real <select>, so after each pick copy the selected values
// onto the toggle and the hidden inputs, and fire a plain `change` like a select.
document.addEventListener("change.bs.combobox", (event) => {
  if (event.item?.dataset.bsValue === SELECT_ALL_VALUE) {
    const items = event.item.classList.contains("selected")
      ? menuItems(event.target)
      : [];
    selectComboboxValues(
      event.target,
      items.map((item) => item.dataset.bsValue),
    );
  } else if (event.item?.dataset.bsValue === "") {
    selectComboboxValues(event.target, []);
  }
  syncSelectAllState(event.target);
  syncCombobox(event.target);
  if (event.target.closest("form")) window.hasUnsavedChanges = true;
  event.target.dispatchEvent(new Event("change", { bubbles: true }));
});

document.addEventListener("show.bs.combobox", (event) => {
  const { bsMinWidth, bsMaxWidth, bsMenuWidth } = event.target.dataset;
  const minWidth = Math.max(
    event.target.offsetWidth,
    parseInt(bsMinWidth, 10) || 0,
  );
  const maxWidth =
    bsMenuWidth === "toggle" ? minWidth : parseInt(bsMaxWidth, 10);
  const menu = event.target.nextElementSibling;
  menu.style.minWidth = `${minWidth}px`;
  menu.style.maxWidth = maxWidth ? `${Math.max(minWidth, maxWidth)}px` : "";
  syncSelectAllState(event.target);
});

window.addEventListener(
  "click",
  (event) => {
    const clear = event.target.closest(".combobox-clear");
    if (clear) {
      event.stopPropagation();
      const toggle = clear
        .closest(".ct-combobox")
        .querySelector(":scope > .combobox-toggle");
      selectComboboxValues(toggle, []);
      syncSelectAllState(toggle);
      if (toggle.closest("form")) window.hasUnsavedChanges = true;
      toggle.dispatchEvent(new Event("change", { bubbles: true }));
      return;
    }
    const remove = event.target.closest(".ct-combobox .chip-dismiss");
    if (!remove) return;
    event.stopPropagation();
    const toggle = remove
      .closest(".ct-combobox")
      .querySelector(":scope > .combobox-toggle");
    const value = CSS.escape(remove.closest(".chip").dataset.bsValue);
    bootstrap.Combobox.getOrCreateInstance(toggle);
    toggle.nextElementSibling
      .querySelector(`.menu-item[data-bs-value="${value}"]`)
      .click();
  },
  true,
);

export function syncCombobox(toggle) {
  const items = [
    ...toggle.nextElementSibling.querySelectorAll(".menu-item.selected"),
  ];
  const inputs = toggle.parentElement.querySelectorAll(
    "input[data-combobox-value]",
  );
  toggle.value = items.map((item) => item.dataset.bsValue).join(",");

  if (toggle.dataset.bsMultiple === "false") {
    inputs[0].value = toggle.value;
    return;
  }

  const blank = toggle.parentElement.querySelector("input");
  inputs.forEach((input) => input.remove());
  items.forEach((item) => {
    const input = blank.cloneNode();
    input.value = item.dataset.bsValue;
    input.dataset.comboboxValue = "";
    toggle.before(input);
  });
  toggle.parentElement
    .querySelector(".ct-combobox-pills")
    ?.replaceChildren(...items.map((item) => buildChip(toggle, item)));
}

function menuItems(toggle) {
  return [
    ...toggle.nextElementSibling.querySelectorAll(
      `.menu-item[data-bs-value]:not([data-bs-value=""]):not([data-bs-value="${SELECT_ALL_VALUE}"])`,
    ),
  ];
}

function optionItems(toggle) {
  return [
    ...toggle.nextElementSibling.querySelectorAll(
      `.menu-item:not([data-bs-value=""]):not([data-bs-value="ct_empty"]):not([data-bs-value="${SELECT_ALL_VALUE}"])`,
    ),
  ];
}

function syncSelectAllState(toggle) {
  const items = menuItems(toggle);
  toggle.nextElementSibling
    .querySelector(`.menu-item[data-bs-value="${SELECT_ALL_VALUE}"]`)
    ?.classList.toggle(
      "all-selected",
      items.length > 0 &&
        items.every((item) => item.classList.contains("selected")),
    );
}

export function selectComboboxValues(toggle, values) {
  const selected = new Set(values.map(String));
  toggle.nextElementSibling
    .querySelectorAll(".menu-item[data-bs-value]")
    .forEach((item) => {
      const isSelected = selected.has(item.dataset.bsValue);
      item.classList.toggle("selected", isSelected);
      item.setAttribute("aria-selected", String(isSelected));
    });
  bootstrap.Combobox.getOrCreateInstance(toggle)._updateToggleText();
  if (selected.size === 0 && !toggle.dataset.bsPlaceholder) {
    const valueDisplay = toggle.querySelector(".combobox-value");
    if (valueDisplay) {
      valueDisplay.textContent = "";
      valueDisplay.classList.add("combobox-placeholder");
    }
  }
  syncCombobox(toggle);
}

function buildChip(toggle, item) {
  const chip = toggle.parentElement
    .querySelector("template[data-combobox-chip]")
    .content.firstElementChild.cloneNode(true);
  chip.dataset.bsValue = item.dataset.bsValue;
  chip.prepend(item.textContent.trim());
  return chip;
}

function addMenuItem(toggle, label, value, data = {}) {
  const menu = toggle.nextElementSibling;
  const template = menu.querySelector("template[data-combobox-option]");
  const item = template
    ? template.content.firstElementChild.cloneNode(true)
    : Object.assign(document.createElement("button"), {
        type: "button",
        className: "menu-item",
      });
  item.dataset.bsValue = value;
  Object.entries(data).forEach(([key, val]) => {
    item.dataset[key] = val;
  });
  item.prepend(label ?? "");
  menu.querySelector(".combobox-no-results").before(item);
  return item;
}

export function addComboboxOption(toggle, value, label) {
  bootstrap.Combobox.getOrCreateInstance(toggle);
  addMenuItem(toggle, label, value).click();
}

export function setComboboxOptions(toggle, options) {
  const menu = toggle.nextElementSibling;
  optionItems(toggle).forEach((item) => item.remove());
  menu.querySelector(".combobox-options")?.replaceChildren();
  options.forEach(([label, value, data]) =>
    addMenuItem(toggle, label, value, data),
  );
  selectComboboxValues(toggle, []);
}

let optionsContainerCount = 0;

export default class extends Controller {
  static values = { fetchUrl: String, dependentFields: Object };

  connect() {
    if (!this.hasFetchUrlValue) return;

    this.form = this.element.closest("form");
    this.changeScope =
      this.form ?? this.element.closest('[data-controller~="filter"]');
    this.menu = this.element.nextElementSibling;
    this.search = this.menu.querySelector(".combobox-search-input");
    this.container = this.menu.querySelector(".combobox-options");
    this.container.id = `ct-combobox-options-${++optionsContainerCount}`;
    this.container.setAttribute("src", this.optionsUrl());
    this.renderObserver = new MutationObserver(this.syncOptions);
    this.renderObserver.observe(this.container, {
      childList: true,
      subtree: true,
    });
    this.search.addEventListener("input", this.debouncedFetchOptions);
    this.changeScope?.addEventListener("change", this.resetOptions);
    this.changeScope?.addEventListener("input", this.resetOptions);
  }

  disconnect() {
    if (!this.hasFetchUrlValue) return;

    clearTimeout(this.searchTimeout);
    this.renderObserver.disconnect();
    this.search.removeEventListener("input", this.debouncedFetchOptions);
    this.changeScope?.removeEventListener("change", this.resetOptions);
    this.changeScope?.removeEventListener("input", this.resetOptions);
  }

  debouncedFetchOptions = () => {
    clearTimeout(this.searchTimeout);
    this.searchTimeout = setTimeout(this.fetchOptions, 300);
  };

  fetchOptions = () => {
    optionItems(this.element).forEach((item) => {
      if (item.classList.contains("selected")) this.container.before(item);
      else if (!this.container.contains(item)) item.remove();
    });
    this.container.setAttribute("loading", "eager");
    this.container.setAttribute("src", this.optionsUrl());
  };

  optionsUrl() {
    const formData = this.form ? new FormData(this.form) : null;
    const resolveValues = formData
      ? (name) =>
          [...formData.getAll(name), ...formData.getAll(`${name}[]`)].filter(
            Boolean,
          )
      : (name) => siblingFilterValues(this.element, name);
    const url = fetchOptionsUrl(
      this.fetchUrlValue,
      this.search.value,
      this.dependentFieldsValue,
      resolveValues,
    );
    url.searchParams.set(
      "multiple",
      this.element.dataset.bsMultiple === "true",
    );
    return url;
  }

  syncOptions = () => {
    const seen = new Set();
    this.menu.querySelectorAll(".menu-item[data-bs-value]").forEach((item) => {
      if (seen.has(item.dataset.bsValue)) item.remove();
      else seen.add(item.dataset.bsValue);
    });
    const values = new Set(
      (this.element.value || "").split(",").filter(Boolean),
    );
    this.menu
      .querySelectorAll(".menu-item.selected")
      .forEach((item) => values.add(item.dataset.bsValue));
    selectComboboxValues(this.element, [...values]);
    this.menu
      .querySelector(".combobox-no-results")
      .classList.toggle("d-none", menuItems(this.element).length > 0);
  };

  resetOptions = (event) => {
    const target = event.target;
    const changed = this.form
      ? (
          target.name ||
          target.closest(".ct-combobox")?.querySelector("input[type=hidden]")
            ?.name
        )?.replace(/\[\]$/, "")
      : target.dataset.dbColumn;
    if (Object.values(this.dependentFieldsValue).includes(changed)) {
      setComboboxOptions(this.element, []);
      this.element.dispatchEvent(new Event("change", { bubbles: true }));
      this.fetchOptions();
    }
  };

  populateOptions(field, options) {
    setComboboxOptions(
      field,
      options.map((option) => {
        if (Array.isArray(option)) return option;
        if (typeof option === "object") {
          return [
            option.text ?? option.name ?? option.label,
            option.value ?? option.id,
          ];
        }
        return [option, option];
      }),
    );
    field.dispatchEvent(new Event("change", { bubbles: true }));
  }
}
