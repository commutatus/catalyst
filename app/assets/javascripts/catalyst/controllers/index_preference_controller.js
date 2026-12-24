import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

import {
  clearViewState,
  getViewState,
  markViewChanged,
  setViewState,
  VIEW_CHANGED_EVENT,
} from "catalyst/utils/view_state";

const ITEM_SELECTOR = "[data-section='ct-index-preference-item']";
const CHECKBOX_SELECTOR = '[data-behaviour="manage-column-checkbox"]';

export default class extends Controller {
  connect() {
    this.storageKey = this.element.dataset.storageKey;

    if (this.element.id === "columnActionModal") {
      this.connectModal();
    } else if (this.element.querySelector('[data-behaviour="ct-per-page"]')) {
      this.connectPerPage();
    }
  }

  disconnect() {
    this.disconnectModal();
    this.disconnectPerPage();
  }

  connectModal() {
    this.serverColumns = this.modalColumns();

    this.searchInput = this.element.querySelector("#manage-column-search");
    this.searchInputHandler = (event) => this.searchColumns(event);
    this.searchInput?.addEventListener("input", this.searchInputHandler);

    this.columnCheckboxHandler = (event) => this.toggleColumn(event);
    this.columnCheckboxes = this.element.querySelectorAll(CHECKBOX_SELECTOR);
    this.columnCheckboxes.forEach((checkbox) => {
      checkbox.addEventListener("change", this.columnCheckboxHandler);
    });

    this.applyButton = this.element.querySelector(
      '[data-behaviour="apply-index-preference"]',
    );
    this.applyHandler = () => this.applyColumns();
    this.applyButton?.addEventListener("click", this.applyHandler);

    this.resetButton = this.element.querySelector(
      '[data-behaviour="reset-index-preference"]',
    );
    this.resetHandler = () => this.resetView();
    this.resetButton?.addEventListener("click", this.resetHandler);

    this.hiddenModalHandler = () => this.resetModal();
    this.element.addEventListener("hidden.bs.dialog", this.hiddenModalHandler);

    this.frameLoadHandler = () => this.renderTable(this.appliedColumns());
    document.addEventListener("turbo:frame-load", this.frameLoadHandler);

    const storedColumns = getViewState(this.storageKey).columns;
    if (storedColumns) {
      this.renderModal(storedColumns);
      this.renderTable(storedColumns);
    }

    this.toggleResetButton();
    this.restorePerPage();
  }

  connectPerPage() {
    this.perPageHandler = (event) => this.updatePerPage(event);
    this.perPageLinks = this.element.querySelectorAll(
      '[data-behaviour="ct-per-page"]',
    );
    this.perPageLinks.forEach((link) => {
      link.addEventListener("click", this.perPageHandler);
    });
  }

  disconnectModal() {
    this.searchInput?.removeEventListener("input", this.searchInputHandler);

    this.columnCheckboxes?.forEach((checkbox) => {
      checkbox.removeEventListener("change", this.columnCheckboxHandler);
    });

    this.applyButton?.removeEventListener("click", this.applyHandler);
    this.resetButton?.removeEventListener("click", this.resetHandler);
    this.hiddenModalHandler &&
      this.element.removeEventListener(
        "hidden.bs.dialog",
        this.hiddenModalHandler,
      );
    this.frameLoadHandler &&
      document.removeEventListener("turbo:frame-load", this.frameLoadHandler);
  }

  disconnectPerPage() {
    this.perPageLinks?.forEach((link) => {
      link.removeEventListener("click", this.perPageHandler);
    });
  }

  toggleColumn(event) {
    const checkbox = event.currentTarget;
    const item = checkbox.closest(ITEM_SELECTOR);

    if (checkbox.checked) {
      this.visibleColumnsList().appendChild(item);
    } else {
      this.hiddenColumnsList().prepend(item);
    }

    this.toggleHiddenWrapper();
  }

  applyColumns() {
    const columns = this.modalColumns();

    setViewState(this.storageKey, { columns });
    markViewChanged();
    document.dispatchEvent(new CustomEvent(VIEW_CHANGED_EVENT));
    this.renderTable(columns);
    this.toggleResetButton();
    bootstrap.Dialog.getInstance(this.element)?.hide();
  }

  resetView() {
    clearViewState(this.storageKey);
    this.renderModal({
      visible: JSON.parse(this.element.dataset.defaultColumns),
      hidden: JSON.parse(this.element.dataset.defaultHiddenColumns || "[]"),
    });

    const url = new URL(window.location.href);
    url.searchParams.set("page", "1");
    url.searchParams.set("per_page", this.element.dataset.defaultPerPage);
    history.replaceState(history.state, "", url);

    markViewChanged();
    document.dispatchEvent(
      new CustomEvent(VIEW_CHANGED_EVENT, {
        detail: { afterSave: () => Turbo.visit(url.toString()) },
      }),
    );
  }

  toggleResetButton() {
    const show =
      this.element.dataset.hasCurrentView === "true" ||
      Object.keys(getViewState(this.storageKey)).length > 0;
    this.resetButton?.parentElement.classList.toggle("hidden", !show);
  }

  appliedColumns() {
    return getViewState(this.storageKey).columns || this.serverColumns;
  }

  modalColumns() {
    return {
      visible: this.columnNamesIn(this.visibleColumnsList()),
      hidden: this.columnNamesIn(this.hiddenColumnsList()),
    };
  }

  columnNamesIn(list) {
    if (!list) return [];

    return [...list.querySelectorAll(CHECKBOX_SELECTOR)].map(
      (checkbox) => checkbox.value,
    );
  }

  renderModal({ visible = [], hidden = [] }) {
    // Columns of different associations can share a name, so each name keeps a list of items.
    const items = new Map();
    this.element.querySelectorAll(ITEM_SELECTOR).forEach((item) => {
      const name = item.querySelector(CHECKBOX_SELECTOR).value;
      items.set(name, [...(items.get(name) || []), item]);
    });

    const place = (name, list, checked) => {
      if (!list) return;

      const item = items.get(name)?.shift();
      if (!item) return;

      item.querySelector(CHECKBOX_SELECTOR).checked = checked;
      list.appendChild(item);
    };

    visible.forEach((name) => place(name, this.visibleColumnsList(), true));
    hidden.forEach((name) => place(name, this.hiddenColumnsList(), false));
    [...items].forEach(([name, unplaced]) =>
      [...unplaced].forEach(() => place(name, this.visibleColumnsList(), true)),
    );

    this.toggleHiddenWrapper();
  }

  renderTable({ visible = [], hidden = [] }) {
    const hiddenNames = new Set(hidden);
    const rank = (name) => {
      const index = visible.indexOf(name);
      if (index >= 0) return index;

      return hiddenNames.has(name) ? Infinity : visible.length;
    };

    document.querySelectorAll("table.index-table tr").forEach((row) => {
      const cells = [...row.children].filter((cell) => cell.dataset.columnName);
      if (cells.length === 0) return;

      const anchor = cells[cells.length - 1].nextSibling;
      cells
        .sort((a, b) => rank(a.dataset.columnName) - rank(b.dataset.columnName))
        .forEach((cell) => {
          cell.classList.toggle(
            "d-none",
            hiddenNames.has(cell.dataset.columnName),
          );
          // eslint-disable-next-line unicorn/prefer-modern-dom-apis -- insertBefore accepts a null anchor (appends); anchor.before() would throw
          row.insertBefore(cell, anchor);
        });
    });
  }

  visibleColumnsList() {
    return this.element.querySelector(".visible-columns-list");
  }

  hiddenColumnsList() {
    return this.element.querySelector(".hidden-columns-list");
  }

  hiddenColumnsWrapper() {
    return this.element.querySelector(".hidden-columns-wrapper");
  }

  toggleHiddenWrapper() {
    const wrapper = this.hiddenColumnsWrapper();
    if (!wrapper) return;

    const hasHiddenItems = this.hiddenColumnsList()?.children.length > 0;
    wrapper.classList.toggle("hidden", !hasHiddenItems);
  }

  updatePerPage(event) {
    event.preventDefault();

    const { perPage } = event.currentTarget.dataset;
    setViewState(this.storageKey, { perPage });

    const url = new URL(window.location.href);
    url.searchParams.set("page", "1");
    url.searchParams.set("per_page", perPage);
    markViewChanged();
    Turbo.visit(url.toString());
  }

  restorePerPage() {
    const { perPage } = getViewState(this.storageKey);
    const url = new URL(window.location.href);
    const activePerPage = document.querySelector(
      '[data-behaviour="ct-per-page"].active',
    )?.dataset.perPage;

    if (
      !perPage ||
      perPage === activePerPage ||
      url.searchParams.has("per_page") ||
      url.searchParams.has("current_ct_page_view_id")
    ) {
      return;
    }

    url.searchParams.set("per_page", perPage);
    Turbo.visit(url.toString(), { action: "replace" });
  }

  searchColumns() {
    const searchText = this.searchInput.value.toLowerCase();
    const items = this.element.querySelectorAll(ITEM_SELECTOR);

    items.forEach((item) => {
      const name = item
        .querySelector("[data-section='ct-index-preference-item-name']")
        .textContent.toLowerCase();
      item.style.display =
        name.includes(searchText) || searchText === "" ? "" : "none";
    });
  }

  resetModal() {
    if (this.searchInput) {
      this.searchInput.value = "";
      this.searchColumns();
    }
    this.renderModal(this.appliedColumns());
  }
}
