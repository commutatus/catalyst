import { Controller } from "@hotwired/stimulus";

import { fetchOptionsUrl } from "catalyst/utils/fetch_options";

// The table_select form input (Catalyst::UI::TableSelect): clicking a row toggles
// its checkbox, the header checkbox toggles every row and the toolbar counts the
// picked rows.
//
// A remote table (fetchUrl) loads its rows into a Turbo Frame, whose pager and
// per-page links reload it on their own. Search and dependent fields reload it
// here, and picks the current page doesn't show are kept as hidden inputs.
export default class extends Controller {
  static targets = ["input", "all", "count", "search", "frame", "selection"];

  static values = { fetchUrl: String, dependentFields: Object, name: String };

  connect() {
    this.selected = new Set(
      [...this.selectionInputs(), ...this.inputTargets]
        .filter((input) => input.type === "hidden" || input.checked)
        .map((input) => input.value)
        .filter(Boolean),
    );
    if (this.hasFrameTarget) {
      this.form = this.element.closest("form");
      this.form?.addEventListener("change", this.dependentChanged);
      this.reload();
    }
    this.refresh();
  }

  disconnect() {
    this.form?.removeEventListener("change", this.dependentChanged);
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

  // Like a file manager: with nothing on the page picked the header picks every
  // row; with some or all picked (– or ✓) it clears the page.
  toggleAll() {
    const inputs = this.inputTargets.filter((input) => !input.disabled);
    const check = !inputs.some((input) => input.checked);
    inputs
      .filter((input) => input.checked !== check)
      .forEach((input) => {
        input.checked = check;
        input.dispatchEvent(new Event("change", { bubbles: true }));
      });
    this.refresh();
  }

  sync({ target }) {
    if (target.checked) this.selected.add(target.value);
    else this.selected.delete(target.value);
    this.refresh();
  }

  // A page of rows arrived: check the picked ones and keep the rest as hidden inputs.
  restore() {
    this.inputTargets.forEach((input) => {
      input.checked = this.selected.has(input.value);
    });

    const shown = new Set(this.inputTargets.map((input) => input.value));
    this.selectionTarget.replaceChildren(
      ...[...this.selected]
        .filter((value) => !shown.has(value))
        .map((value) =>
          Object.assign(document.createElement("input"), {
            type: "hidden",
            name: this.nameValue,
            disabled: this.searchTarget.disabled,
            value,
          }),
        ),
    );
    this.refresh();
  }

  search() {
    clearTimeout(this.searchTimeout);
    this.searchTimeout = setTimeout(() => this.reload(), 300);
  }

  dependentChanged = (event) => {
    const name = event.target.name?.replace(/\[\]$/, "");
    if (name && Object.values(this.dependentFieldsValue).includes(name)) {
      this.reload();
    }
  };

  // Back to page one with the current search and dependent values, keeping the page size.
  reload() {
    const formData = new FormData(this.form ?? undefined);
    const url = fetchOptionsUrl(
      this.fetchUrlValue,
      this.searchTarget.value,
      this.dependentFieldsValue,
      (name) =>
        [...formData.getAll(name), ...formData.getAll(`${name}[]`)].filter(
          Boolean,
        ),
    );
    const { src } = this.frameTarget;
    const perPage = src
      ? new URL(src, window.location.origin).searchParams.get("per_page")
      : null;
    if (perPage) url.searchParams.set("per_page", perPage);
    this.frameTarget.src = url.toString();
  }

  refresh() {
    if (this.hasCountTarget) {
      this.countTarget.textContent = `${this.selected.size} selected`;
      this.countTarget.classList.toggle("hidden", this.selected.size === 0);
    }
    if (!this.hasAllTarget) return;

    const checked = this.inputTargets.filter((input) => input.checked).length;
    this.allTarget.checked =
      checked > 0 && checked === this.inputTargets.length;
    this.allTarget.indeterminate =
      checked > 0 && checked < this.inputTargets.length;
  }

  selectionInputs() {
    return this.hasSelectionTarget
      ? [...this.selectionTarget.querySelectorAll("input")]
      : [];
  }
}
