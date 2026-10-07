import { Controller } from "@hotwired/stimulus";
import {
  getParamsAsObject,
  hasActiveFilters
} from "cm_admin/controllers/filter_controller";
import {
  CLEARED_VIEW_PARAM,
  clearViewState,
  getViewState,
  takeViewChanged,
  VIEW_CHANGED_EVENT
} from "cm_admin/utils/view_state";
import * as bootstrap from "bootstrap";

export default class extends Controller {
  static targets = [
    "list",
    "searchInput",
    "filterParams",
    "sortParams",
    "visibleColumns",
    "hiddenColumns",
    "recordsPerPage",
    "viewType",
    "nameInput",
    "destroyModal",
    "destroyForm",
    "destroyName",
    "editModal",
    "editForm",
    "editNameInput",
    "viewButton",
    "viewButtonLabel"
  ];

  connect() {
    this.autoSave = this.autoSave.bind(this);
    document.addEventListener("turbo:frame-load", this.autoSave);
    document.addEventListener(VIEW_CHANGED_EVENT, this.autoSave);
    this.autoSave();
  }

  disconnect() {
    document.removeEventListener("turbo:frame-load", this.autoSave);
    document.removeEventListener(VIEW_CHANGED_EVENT, this.autoSave);
    clearTimeout(this.savedTimeout);
  }

  autoSave(event) {
    this.updateViewButtonLabel();
    const afterSave = event?.detail?.afterSave;
    const url = this.element.dataset.currentViewUpdateUrl;
    if (!takeViewChanged() || !url) return afterSave?.();

    this.fillViewFields();
    const body = new FormData();
    this.viewFields().forEach((field) => body.append(field.name, field.value));

    fetch(url, {
      method: "PUT",
      headers: {
        Accept: "text/vnd.turbo-stream.html",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')
          ?.content
      },
      body
    })
      .then((response) => {
        if (!response.ok) throw new Error(response.statusText);
        return response.text();
      })
      .then((html) => {
        Turbo.renderStreamMessage(html);
        this.showSavedState();
      })
      .catch((error) => console.error("Error auto-saving view:", error))
      .finally(() => afterSave?.());
  }

  viewFields() {
    return [
      this.filterParamsTarget,
      this.sortParamsTarget,
      this.visibleColumnsTarget,
      this.hiddenColumnsTarget,
      this.recordsPerPageTarget,
      this.viewTypeTarget
    ];
  }

  updateViewButtonLabel() {
    if (!this.hasViewButtonLabelTarget) return;

    this.fillViewFields();
    const isDefaultView = this.viewFields().every(
      (field) => field.value === field.dataset.default
    );
    this.viewButtonLabelTarget.textContent = isDefaultView
      ? "Saved Views"
      : "Save View";
  }

  showSavedState() {
    if (!this.hasViewButtonTarget) return;

    clearTimeout(this.savedTimeout);
    this.originalViewButtonContent =
      this.originalViewButtonContent || this.viewButtonTarget.innerHTML;
    this.viewButtonTarget.innerHTML =
      'Saved <i class="fa-regular fa-circle-check"></i>';

    this.savedTimeout = setTimeout(() => {
      this.viewButtonTarget.innerHTML = this.originalViewButtonContent;
      this.originalViewButtonContent = null;
    }, 3000);
  }

  search() {
    const term = this.searchInputTarget.value.trim();
    const url = new URL(
      this.searchInputTarget.dataset.listUrl,
      window.location.href
    );

    if (term) {
      url.searchParams.set("search", term);
    } else {
      url.searchParams.delete("search");
    }

    fetch(url, {
      headers: { Accept: "text/vnd.turbo-stream.html" }
    })
      .then((response) => response.text())
      .then((html) => Turbo.renderStreamMessage(html))
      .catch((error) => {
        console.error("Error searching saved views:", error);
      });
  }

  reset() {
    this.searchInputTarget.value = "";
    this.search();
  }

  applyView(event) {
    event.preventDefault();

    const url = this.urlWithoutViewParams();
    const viewParams = new URLSearchParams(
      event.currentTarget.dataset.viewParams || ""
    );

    viewParams.forEach((value, key) => url.searchParams.append(key, value));

    clearViewState(this.element.dataset.storageKey);
    Turbo.visit(url.toString());
  }

  async copyLink(event) {
    event.preventDefault();

    const url = new URL(
      event.currentTarget.dataset.viewParams,
      window.location.href
    );

    try {
      await navigator.clipboard.writeText(url.toString());
      window.toastMessage?.("Link copied to clipboard.", "success");
    } catch (error) {
      console.error("Error copying view link:", error);
    }
  }

  clearView(event) {
    event.preventDefault();
    event.stopPropagation();

    const url = this.urlWithoutViewParams();
    url.searchParams.set(CLEARED_VIEW_PARAM, "true");

    clearViewState(this.element.dataset.storageKey);
    Turbo.visit(url.toString());
  }

  urlWithoutViewParams() {
    const url = new URL(window.location.href);

    for (const key of [...url.searchParams.keys()]) {
      if (
        key === "current_ct_page_view_id" ||
        key === CLEARED_VIEW_PARAM ||
        key === "filters" ||
        key === "page" ||
        key === "sort" ||
        key === "view_type" ||
        key === "per_page" ||
        key.startsWith("sort[")
      ) {
        url.searchParams.delete(key);
      }
    }

    return url;
  }

  captureCurrentView() {
    this.fillViewFields();
    if (this.hasNameInputTarget) {
      this.nameInputTarget.classList.remove("is-invalid");
      this.nameInputTarget.value = "";
      this.nameInputTarget.focus();
    }
  }

  fillViewFields() {
    const viewParams = getParamsAsObject(window.location.search);

    const columns = getViewState(this.element.dataset.storageKey).columns || {
      visible: this.columnNames(".visible-columns-list"),
      hidden: this.columnNames(".hidden-columns-list")
    };

    this.filterParamsTarget.value = JSON.stringify(
      hasActiveFilters(viewParams.filters)
        ? viewParams.filters
        : JSON.parse(this.filterParamsTarget.dataset.default)
    );
    this.sortParamsTarget.value = viewParams.sort
      ? JSON.stringify(viewParams.sort)
      : this.sortParamsTarget.dataset.default;
    this.visibleColumnsTarget.value = JSON.stringify(columns.visible);
    this.hiddenColumnsTarget.value = JSON.stringify(columns.hidden);
    this.recordsPerPageTarget.value = this.currentPerPage(viewParams);
    this.viewTypeTarget.value = viewParams.view_type || "table";
  }

  validateSave(event) {
    if (!this.nameInputTarget.value.trim()) {
      event.preventDefault();
      event.stopImmediatePropagation();
      this.nameInputTarget.classList.add("is-invalid");
      return;
    }

    clearViewState(this.element.dataset.storageKey);
    this.hideModal(event);
  }

  clearNameError() {
    this.nameInputTarget.classList.remove("is-invalid");
  }

  columnNames(listSelector) {
    return [
      ...document.querySelectorAll(
        `#columnActionModal ${listSelector} [data-behaviour="manage-column-checkbox"]`
      )
    ].map((checkbox) => checkbox.value);
  }

  currentPerPage(viewParams) {
    const activePerPage = document.querySelector(
      '[data-behaviour="cm-per-page"].active'
    );
    return (
      viewParams.per_page ||
      activePerPage?.dataset.perPage ||
      this.recordsPerPageTarget.dataset.default
    );
  }

  prepareActionMenu(event) {
    const button = event.currentTarget;
    const gap =
      button.closest(".dropdown-menu").getBoundingClientRect().right -
      button.getBoundingClientRect().right +
      4;

    bootstrap.Dropdown.getOrCreateInstance(button, {
      popperConfig: (config) => ({
        ...config,
        placement: "right-start",
        modifiers: [
          ...config.modifiers,
          { name: "offset", options: { offset: [0, gap] } }
        ]
      })
    });
  }

  showActionMenu({ currentTarget }) {
    currentTarget.menu = currentTarget.querySelector(".dropdown-menu");
    currentTarget.closest("turbo-frame").append(currentTarget.menu);
  }

  hideActionMenu({ currentTarget }) {
    currentTarget.append(currentTarget.menu);
  }

  openDeleteModal(event) {
    event.preventDefault();

    const link = event.currentTarget;
    const url = link.dataset.destroyUrl;
    const name = link.dataset.destroyName;

    if (!url || !this.hasDestroyFormTarget) return;

    this.destroyFormTarget.action = url;
    if (this.hasDestroyNameTarget) {
      this.destroyNameTarget.textContent = name || "";
    }

    const modalInstance = bootstrap.Modal.getOrCreateInstance(
      this.destroyModalTarget
    );
    modalInstance.show();
  }

  openEditModal(event) {
    event.preventDefault();

    const link = event.currentTarget;
    const url = link.dataset.editUrl;

    if (!url || !this.hasEditFormTarget) return;

    this.editFormTarget.action = url;
    this.editFormTarget.dataset.editCurrent = link.dataset.editCurrent;
    this.editNameInputTarget.value = link.dataset.editName || "";
    this.editNameInputTarget.classList.remove("is-invalid");

    bootstrap.Modal.getOrCreateInstance(this.editModalTarget).show();
  }

  focusEditName() {
    this.editNameInputTarget.focus();
  }

  validateEdit(event) {
    const name = this.editNameInputTarget.value.trim();
    if (!name) {
      event.preventDefault();
      event.stopImmediatePropagation();
      this.editNameInputTarget.classList.add("is-invalid");
      return;
    }

    if (this.editFormTarget.dataset.editCurrent === "true") {
      const nameElement = this.element.querySelector(
        ".ct-page-view-button__name"
      );
      if (nameElement) {
        nameElement.textContent = name;
        nameElement.title = name;
      }
    }

    this.hideModal(event);
  }

  clearEditNameError() {
    this.editNameInputTarget.classList.remove("is-invalid");
  }

  hideModal(event) {
    const modalElement = event.target.closest(".modal");
    if (!modalElement) return;

    const modalInstance = bootstrap.Modal.getInstance(modalElement);
    if (modalInstance) {
      modalInstance.hide();
    }

    // Remove the modal and backdrop synchronously so that a Turbo frame
    // replacement does not leave orphaned modal backdrops behind.
    modalElement.classList.remove("show");
    modalElement.setAttribute("aria-hidden", "true");
    modalElement.style.display = "none";
    document.body.classList.remove("modal-open");
    document
      .querySelectorAll(".modal-backdrop")
      .forEach((backdrop) => backdrop.remove());
  }
}
