import { Controller } from "@hotwired/stimulus";
import {
  fetchOptionPairs,
  siblingFilterValues
} from "cm_admin/utils/fetch_options";

const CHECK_ICON =
  '<svg class="menu-item-check" xmlns="http://www.w3.org/2000/svg" width="16" height="16" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" viewBox="0 0 16 16" aria-hidden="true"><path d="m2 7 4 5 8-8"/></svg>';

// A combobox has no real <select>, so after each pick copy the selected values
// onto the toggle and the hidden inputs, and fire a plain `change` like a select.
document.addEventListener("change.bs.combobox", (event) => {
  syncCombobox(event.target);
  if (event.target.closest("form")) window.hasUnsavedChanges = true;
  event.target.dispatchEvent(new Event("change", { bubbles: true }));
});

document.addEventListener("show.bs.combobox", (event) => {
  const minWidth = Math.max(
    event.target.offsetWidth,
    parseInt(event.target.dataset.bsMinWidth, 10) || 0
  );
  event.target.nextElementSibling.style.minWidth = `${minWidth}px`;
});

window.addEventListener(
  "click",
  (event) => {
    const remove = event.target.closest(".cm-combobox-pill-remove");
    if (!remove) return;
    event.stopPropagation();
    const toggle = remove
      .closest(".cm-combobox")
      .querySelector(":scope > .combobox-toggle");
    const value = CSS.escape(remove.parentElement.dataset.bsValue);
    bootstrap.Combobox.getOrCreateInstance(toggle);
    toggle.nextElementSibling
      .querySelector(`.menu-item[data-bs-value="${value}"]`)
      .click();
  },
  true
);

export function syncCombobox(toggle) {
  const items = [
    ...toggle.nextElementSibling.querySelectorAll(".menu-item.selected")
  ];
  const inputs = toggle.parentElement.querySelectorAll(
    "input[data-combobox-value]"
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
    .querySelector(".cm-combobox-pills")
    ?.replaceChildren(...items.map(buildPill));
}

function buildPill(item) {
  const pill = document.createElement("span");
  pill.className = "cm-combobox-pill";
  pill.dataset.bsValue = item.dataset.bsValue;
  pill.textContent = item.textContent.trim();
  pill.insertAdjacentHTML(
    "beforeend",
    '<span class="cm-combobox-pill-remove">×</span>'
  );
  return pill;
}

function addMenuItem(toggle, label, value) {
  const item = document.createElement("button");
  item.type = "button";
  item.className = "menu-item";
  item.dataset.bsValue = value;
  item.textContent = label;
  if (toggle.dataset.bsMultiple === "true") {
    item.insertAdjacentHTML("beforeend", CHECK_ICON);
  }
  toggle.nextElementSibling.querySelector(".combobox-no-results").before(item);
  return item;
}

export function addComboboxOption(toggle, value, label) {
  bootstrap.Combobox.getOrCreateInstance(toggle);
  addMenuItem(toggle, label, value).click();
}

export function setComboboxOptions(toggle, options) {
  const menu = toggle.nextElementSibling;
  menu
    .querySelectorAll(
      '.menu-item:not([data-bs-value=""]):not([data-bs-value="cm_empty"]):not([data-bs-value="cm_select_all"])'
    )
    .forEach((item) => item.remove());
  menu.querySelector(".selected")?.classList.remove("selected");
  options.forEach(([label, value]) => addMenuItem(toggle, label, value));

  const display = toggle.querySelector(".combobox-value");
  display.textContent = toggle.dataset.bsPlaceholder;
  display.classList.add("combobox-placeholder");
  syncCombobox(toggle);
}

function replaceUnselectedOptions(toggle, options) {
  const menu = toggle.nextElementSibling;
  menu
    .querySelectorAll(
      '.menu-item:not(.selected):not([data-bs-value=""]):not([data-bs-value="cm_empty"]):not([data-bs-value="cm_select_all"])'
    )
    .forEach((item) => item.remove());
  const selected = [...menu.querySelectorAll(".menu-item.selected")].map(
    (item) => item.dataset.bsValue
  );
  options
    .filter(([, value]) => !selected.includes(String(value)))
    .forEach(([label, value]) => addMenuItem(toggle, label, value));
  menu
    .querySelector(".combobox-no-results")
    .classList.toggle("d-none", options.length > 0);
}

export default class extends Controller {
  static values = { fetchUrl: String, dependentFields: Object };

  connect() {
    if (!this.hasFetchUrlValue) return;

    this.form = this.element.closest("form");
    this.changeScope =
      this.form ?? this.element.closest('[data-controller~="filter"]');
    this.search = this.element.nextElementSibling.querySelector(
      ".combobox-search-input"
    );
    this.element.addEventListener("shown.bs.combobox", this.fetchOptions);
    this.search.addEventListener("input", this.debouncedFetchOptions);
    this.changeScope?.addEventListener("change", this.resetOptions);
  }

  disconnect() {
    if (!this.hasFetchUrlValue) return;

    this.element.removeEventListener("shown.bs.combobox", this.fetchOptions);
    this.search.removeEventListener("input", this.debouncedFetchOptions);
    this.changeScope?.removeEventListener("change", this.resetOptions);
  }

  debouncedFetchOptions = () => {
    clearTimeout(this.searchTimeout);
    this.searchTimeout = setTimeout(this.fetchOptions, 300);
  };

  fetchOptions = async () => {
    const formData = this.form ? new FormData(this.form) : null;
    const resolveValues = formData
      ? (name) =>
          [...formData.getAll(name), ...formData.getAll(`${name}[]`)].filter(
            Boolean
          )
      : (name) => siblingFilterValues(this.element, name);

    this.request?.abort();
    this.request = new AbortController();
    const options = await fetchOptionPairs(
      this.fetchUrlValue,
      this.search.value,
      this.dependentFieldsValue,
      resolveValues,
      this.request.signal
    );
    if (options) replaceUnselectedOptions(this.element, options);
  };

  resetOptions = (event) => {
    const changed = event.target.dataset.cmId ?? event.target.dataset.dbColumn;
    if (changed in this.dependentFieldsValue) {
      setComboboxOptions(this.element, []);
      this.element.dispatchEvent(new Event("change", { bubbles: true }));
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
            option.value ?? option.id
          ];
        }
        return [option, option];
      })
    );
    field.dispatchEvent(new Event("change", { bubbles: true }));
  }
}
