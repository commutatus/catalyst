import { Controller } from "@hotwired/stimulus";
import { getParamsAsObject } from "./filter_controller";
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
    "destroyName"
  ];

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

    const url = new URL(window.location.href);
    const viewParams = new URLSearchParams(
      event.currentTarget.dataset.viewParams || ""
    );

    for (const key of [...url.searchParams.keys()]) {
      if (
        key === "current_ct_page_view_id" ||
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

    viewParams.forEach((value, key) => url.searchParams.append(key, value));

    Turbo.visit(url.toString());
  }

  captureCurrentView() {
    const viewParams = getParamsAsObject(window.location.search);

    this.filterParamsTarget.value = JSON.stringify(viewParams.filters || {});
    this.sortParamsTarget.value = JSON.stringify(viewParams.sort || {});
    this.visibleColumnsTarget.value = JSON.stringify(
      this.columnNames(".visible-columns-list")
    );
    this.hiddenColumnsTarget.value = JSON.stringify(
      this.columnNames(".hidden-columns-list")
    );
    this.recordsPerPageTarget.value = this.currentPerPage(viewParams);
    this.viewTypeTarget.value = viewParams.view_type;

    if (this.hasNameInputTarget) {
      this.nameInputTarget.value = "";
      this.nameInputTarget.focus();
    }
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
    return viewParams.per_page || activePerPage?.dataset.perPage || "";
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
