import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = {
    url: String,
    filterValue: String,
    dbColumn: String,
    filterType: String,
  };

  connect() {
    this.optionsLoaded = false;
    this.abortController = null;

    const chip = this.element.querySelector(".filter-chip");
    if (chip) {
      this.filterTypeValue = chip.dataset.filterType || "";
    }

    this.dropdownHandler = this.onDropdownShown.bind(this);
    this.element.addEventListener("shown.bs.dropdown", this.dropdownHandler);

    this.clickHandler = this.onChipClick.bind(this);
    if (chip) {
      chip.addEventListener("click", this.clickHandler);
    }

    this.optionClickHandler = this.onOptionClick.bind(this);
    this.element.addEventListener("click", this.optionClickHandler);

    this.loadChipLabelsIfNeeded();
  }

  disconnect() {
    this.element.removeEventListener("shown.bs.dropdown", this.dropdownHandler);
    const chipEl = this.element.querySelector(".filter-chip");
    if (chipEl) {
      chipEl.removeEventListener("click", this.clickHandler);
    }
    this.element.removeEventListener("click", this.optionClickHandler);
    this.abortController?.abort();
  }

  onDropdownShown() {
    this.loadOptions();
  }

  onChipClick() {
    setTimeout(() => this.loadOptions(), 100);
  }

  onOptionClick(event) {
    const item = event.target.closest('[data-behaviour="select-option"]');
    if (!item || this.filterTypeValue !== "single_select") return;
    this.filterValueValue = item.dataset.value || "";
  }

  loadChipLabelsIfNeeded() {
    const values = this.getAppliedValues();
    if (values.length === 0) return;

    const url =
      this.urlValue +
      "?db_column=" +
      encodeURIComponent(this.dbColumnValue) +
      "&values[]=" +
      values.map(encodeURIComponent).join("&values[]=");

    fetch(url, { headers: { Accept: "application/json" } })
      .then((res) => res.json())
      .then((data) => this.updateChipText(data.labels || {}))
      .catch(() => {});
  }

  async loadOptions() {
    if (this.optionsLoaded) return;

    const listArea = this.element.querySelector(
      '[data-behaviour="lazy-filter-list"]',
    );
    if (!listArea) return;

    listArea.innerHTML =
      '<div class="lazy-filter-loading">' +
      '<span class="lazy-filter-loading-bar"></span>' +
      '<span class="lazy-filter-loading-bar"></span>' +
      '<span class="lazy-filter-loading-bar"></span>' +
      "</div>";

    const url =
      this.urlValue + "?db_column=" + encodeURIComponent(this.dbColumnValue);

    this.abortController?.abort();
    this.abortController = new AbortController();

    try {
      const res = await fetch(url, {
        headers: { Accept: "application/json" },
        signal: this.abortController.signal,
      });
      const data = await res.json();
      this.renderOptions(data.options || []);
      this.optionsLoaded = true;
    } catch (e) {
      if (e.name === "AbortError") return;
      listArea.innerHTML =
        '<div class="text-center p-2 text-danger">Failed to load options</div>';
    }
  }

  renderOptions(options) {
    const listArea = this.element.querySelector(
      '[data-behaviour="lazy-filter-list"]',
    );
    if (!listArea) return;

    const isMultiSelect = this.filterTypeValue === "multi_select";
    const currentValue = this.getCurrentValue(isMultiSelect);

    listArea.innerHTML = "";

    if (options.length === 0) {
      listArea.innerHTML =
        '<div class="text-center p-2 text-muted">No options</div>';
      return;
    }

    const fragment = document.createDocumentFragment();

    options.forEach((opt) => {
      const isSelected = isMultiSelect
        ? currentValue.includes(String(opt.value))
        : currentValue !== "" && currentValue === String(opt.value);

      const item = document.createElement("div");
      item.className = "pointer list-item" + (isSelected ? " selected" : "");
      item.setAttribute("data-behaviour", "select-option");
      item.setAttribute("data-filter-type", this.filterTypeValue);
      item.setAttribute("data-db-column", this.dbColumnValue);
      item.setAttribute("data-value", opt.value);

      if (isMultiSelect) {
        const checkbox = document.createElement("input");
        checkbox.className = "form-check-input m-0 pointer";
        checkbox.type = "checkbox";
        checkbox.setAttribute("data-behaviour", "multi-select-filter-checkbox");
        checkbox.setAttribute("data-value", opt.value);
        if (isSelected) checkbox.checked = true;
        item.appendChild(checkbox);

        const label = document.createElement("label");
        label.className = "form-check-label pointer";
        label.textContent = opt.text;
        item.appendChild(label);
      } else {
        const span = document.createElement("span");
        span.textContent = opt.text;
        item.appendChild(span);
      }

      fragment.appendChild(item);
    });

    listArea.appendChild(fragment);
  }

  updateChipText(labels) {
    const chipValueSpan = this.element.querySelector(
      ".filter-chip span:not(.filter-name):not(.filter-chip-remove)",
    );

    if (this.filterTypeValue === "multi_select") {
      const chips = this.element.querySelectorAll(
        '[data-behaviour="multi-select-filter-chips-area"] .chip',
      );
      const labelTexts = [];
      chips.forEach((chip) => {
        const rawValue = String(chip.dataset.value);
        const label = labels[rawValue] || rawValue;
        const span = chip.querySelector("span:first-child");
        if (span) span.textContent = label;
        labelTexts.push(label);
      });

      if (chipValueSpan && labelTexts.length > 0) {
        let truncated = labelTexts[0];
        if (labelTexts.length > 1) {
          truncated += " + " + (labelTexts.length - 1);
        }
        chipValueSpan.textContent = truncated;
      }
    } else {
      const rawValue = String(this.filterValueValue || "");
      const label = labels[rawValue];
      if (label && chipValueSpan) {
        chipValueSpan.textContent = label;
      }
    }
  }

  getAppliedValues() {
    if (this.filterTypeValue === "multi_select") {
      const chips = this.element.querySelectorAll(
        '[data-behaviour="multi-select-filter-chips-area"] .chip',
      );
      return Array.from(chips).map((c) => String(c.dataset.value));
    }
    const raw = this.filterValueValue;
    if (raw !== undefined && raw !== null && String(raw).trim() !== "") {
      return [String(raw)];
    }
    return [];
  }

  getCurrentValue(isMultiSelect) {
    if (isMultiSelect) {
      const chips = this.element.querySelectorAll(
        '[data-behaviour="multi-select-filter-chips-area"] .chip',
      );
      return Array.from(chips).map((c) => String(c.dataset.value));
    }
    const raw = this.filterValueValue;
    if (raw !== undefined && raw !== null) {
      return String(raw);
    }
    return "";
  }
}
