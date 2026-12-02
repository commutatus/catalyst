import { Controller } from "@hotwired/stimulus";

import { fetchOptionsUrl } from "catalyst/utils/fetch_options";

// Row selection for a records table used as a form input: clicking a row toggles its checkbox
// or picks its radio button, and the header checkbox selects every row.
//
// With a fetch_url the table is remote: rows and the pagination bar load
// through the signed fetch_options endpoint (search + paging + dependent
// fields), and each selection is mirrored to a hidden input so picked rows
// survive page changes.
export default class extends Controller {
  static targets = ["input", "all", "search", "selection", "pagination"];

  static values = {
    fetchUrl: String,
    dependentFields: Object,
    inputName: String,
    inputAttrs: Object,
  };

  connect() {
    if (this.hasFetchUrlValue) {
      this.selected = new Set(
        [...this.selectionTarget.querySelectorAll("input")].map(
          (input) => input.value,
        ),
      );
      this.form = this.element.closest("form");
      this.form?.addEventListener("change", this.dependentChanged);
      this.element.addEventListener("click", this.onPageClick, true);
      this.load();
    }
    this.sync();
  }

  disconnect() {
    this.form?.removeEventListener("change", this.dependentChanged);
    this.element.removeEventListener("click", this.onPageClick, true);
    clearTimeout(this.searchTimeout);
  }

  toggle(event) {
    if (event.target.closest("a, button, input, label, select, textarea")) {
      return;
    }

    const input = this.inputTargets.find((target) =>
      event.currentTarget.contains(target),
    );
    if (!input || input.disabled) return;

    input.checked = !input.checked;
    input.dispatchEvent(new Event("change", { bubbles: true }));
  }

  toggleAll(event) {
    // Read once: each change below re-syncs the header checkbox.
    const checked = event.target.checked;

    this.inputTargets
      .filter((input) => !input.disabled && input.checked !== checked)
      .forEach((input) => {
        input.checked = checked;
        input.dispatchEvent(new Event("change", { bubbles: true }));
      });
    this.sync();
  }

  sync(event) {
    if (
      this.hasFetchUrlValue &&
      event?.target?.matches('input[data-table-select-target="input"]')
    ) {
      this.recordSelection(event.target);
    }

    if (!this.hasAllTarget) return;

    const checked = this.inputTargets.filter((input) => input.checked).length;
    this.allTarget.checked =
      checked > 0 && checked === this.inputTargets.length;
    this.allTarget.indeterminate =
      checked > 0 && checked < this.inputTargets.length;
  }

  // --- remote fetching ---

  load = (page = 1) => {
    const url = this.optionsUrl();
    url.searchParams.set("page", page);
    if (this.perPage) url.searchParams.set("per_page", this.perPage);
    return this.fetchPage(url);
  };

  fetchPage = async (url) => {
    const res = await fetch(url, { headers: { Accept: "application/json" } });
    if (!res.ok) return;
    const data = await res.json();

    const tbody = this.element.querySelector("tbody");
    tbody.replaceChildren();
    data.rows.forEach((row) => tbody.appendChild(this.buildRow(row)));
    if (tbody.childElementCount === 0) tbody.appendChild(this.emptyRow());

    if (this.hasPaginationTarget && data.pagination != null) {
      // eslint-disable-next-line no-unsanitized/property -- pagination bar rendered by the engine's own endpoint
      this.paginationTarget.innerHTML = data.pagination;
    }
  };

  // Capture-phase interception: pager links and per-page items belong to this
  // field, so Turbo's delegated link handler and index-preference's per-page
  // listener must not see the clicks.
  onPageClick = (event) => {
    const link = event.target.closest("nav.pagination-actions a");
    if (link && link.href) {
      event.preventDefault();
      event.stopImmediatePropagation();
      this.fetchPage(link.href);
      return;
    }

    const perPage = event.target.closest("[data-per-page]");
    if (perPage) {
      event.preventDefault();
      event.stopImmediatePropagation();
      this.perPage = perPage.dataset.perPage;
      this.load(1);
    }
  };

  queueSearch = () => {
    clearTimeout(this.searchTimeout);
    this.searchTimeout = setTimeout(() => this.load(1), 300);
  };

  dependentChanged = (event) => {
    const name = event.target.name?.replace(/\[\]$/, "");
    if (name && Object.values(this.dependentFieldsValue).includes(name)) {
      this.load(1);
    }
  };

  optionsUrl() {
    const formData = this.form ? new FormData(this.form) : null;
    const url = fetchOptionsUrl(
      this.fetchUrlValue,
      this.hasSearchTarget ? this.searchTarget.value : "",
      this.dependentFieldsValue,
      (name) =>
        formData
          ? [...formData.getAll(name), ...formData.getAll(`${name}[]`)].filter(
              Boolean,
            )
          : [],
    );
    return url;
  }

  recordSelection(input) {
    if (input.checked) this.selected.add(input.value);
    else this.selected.delete(input.value);

    const hidden = [...this.selected].map((value) => {
      const field = document.createElement("input");
      field.type = "hidden";
      field.name = this.inputNameValue;
      field.value = value;
      return field;
    });
    this.selectionTarget.replaceChildren(...hidden);
  }

  buildRow(row) {
    const tr = document.createElement("tr");
    tr.className = "body-row";
    tr.dataset.action = "click->table-select#toggle";

    const inputCell = document.createElement("td");
    inputCell.className = "check-box-space";
    inputCell.appendChild(this.buildInput(row));
    tr.appendChild(inputCell);

    row.cells.forEach((cell) => {
      const td = document.createElement("td");
      const wrapper = document.createElement("span");
      wrapper.className = "cell-content-wrapper";
      // eslint-disable-next-line no-unsanitized/property -- cell HTML comes from the engine's field formatters
      wrapper.innerHTML = cell;
      td.appendChild(wrapper);
      tr.appendChild(td);
    });
    return tr;
  }

  buildInput(row) {
    const input = document.createElement("input");
    input.type = "checkbox";
    input.title = "Select";
    input.value = row.value;
    input.setAttribute("value", row.value);
    input.checked = this.selected.has(String(row.value));
    input.dataset.tableSelectTarget = "input";
    input.dataset.action = "change->table-select#sync";

    const attrs = this.hasInputAttrsValue ? this.inputAttrsValue : {};
    input.className = ["check check-sm", attrs.class].filter(Boolean).join(" ");
    Object.entries(attrs).forEach(([key, value]) => {
      if (key === "class") return;
      if (key === "disabled") {
        input.disabled = Boolean(value);
        return;
      }
      input.setAttribute(key, value);
    });
    return input;
  }

  emptyRow() {
    const tr = document.createElement("tr");
    const td = document.createElement("td");
    td.className = "text-center";
    td.colSpan = this.element.querySelectorAll("thead th").length;
    td.textContent = "No records found";
    tr.appendChild(td);
    return tr;
  }
}
