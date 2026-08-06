import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    if (this.element.id === "columnActionModal") {
      this.connectModal();
    } else if (this.element.querySelector('[data-behaviour="cm-per-page"]')) {
      this.connectPerPage();
    }
  }

  disconnect() {
    this.disconnectModal();
    this.disconnectPerPage();
  }

  connectModal() {
    this.searchInput = this.element.querySelector("#manage-column-search");
    this.searchInputHandler = (event) => this.searchColumns(event);
    this.searchInput?.addEventListener("input", this.searchInputHandler);

    this.columnCheckboxHandler = (event) => this.toggleColumn(event);
    this.columnCheckboxes = this.element.querySelectorAll(
      '[data-behaviour="manage-column-checkbox"]',
    );
    this.columnCheckboxes.forEach((checkbox) => {
      checkbox.addEventListener("change", this.columnCheckboxHandler);
    });

    this.resetButton = this.element.querySelector(
      '[data-behaviour="reset-index-preference"]',
    );
    this.resetHandler = () => this.showReset();
    this.resetButton?.addEventListener("click", this.resetHandler);

    this.cancelButton = this.element.querySelector(
      '[data-behaviour="cancel-reset-index-preference"]',
    );
    this.cancelHandler = () => this.cancelReset();
    this.cancelButton?.addEventListener("click", this.cancelHandler);

    this.hiddenModalHandler = () => this.resetModal();
    this.element.addEventListener("hidden.bs.modal", this.hiddenModalHandler);
  }

  connectPerPage() {
    this.perPageHandler = (event) => this.updatePerPage(event);
    this.perPageLinks = this.element.querySelectorAll(
      '[data-behaviour="cm-per-page"]',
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

    this.resetButton?.removeEventListener("click", this.resetHandler);
    this.cancelButton?.removeEventListener("click", this.cancelHandler);
    this.hiddenModalHandler &&
      this.element.removeEventListener(
        "hidden.bs.modal",
        this.hiddenModalHandler,
      );
  }

  disconnectPerPage() {
    this.perPageLinks?.forEach((link) => {
      link.removeEventListener("click", this.perPageHandler);
    });
  }

  toggleColumn(event) {
    const checkbox = event.currentTarget;
    const item = checkbox.closest("[data-section='cm-index-preference-item']");

    if (checkbox.checked) {
      this.visibleColumnsList().appendChild(item);
    } else {
      this.hiddenColumnsList().prepend(item);
    }

    this.renameInputs(this.visibleColumnsList(), "visible_columns");
    this.renameInputs(this.hiddenColumnsList(), "hidden_columns");
    this.toggleHiddenWrapper();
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

  renameInputs(list, attribute) {
    if (!list) return;

    const targetName = `cm_index_preference[${attribute}][]`;
    list
      .querySelectorAll(
        "[data-section='cm-index-preference-item'] input[type='checkbox']",
      )
      .forEach((input) => {
        const name = input.getAttribute("name");
        if (
          name === "cm_index_preference[hidden_columns][]" ||
          name === "cm_index_preference[visible_columns][]"
        ) {
          input.setAttribute("name", targetName);
        }
      });
  }

  toggleHiddenWrapper() {
    const wrapper = this.hiddenColumnsWrapper();
    if (!wrapper) return;

    const hasHiddenItems = this.hiddenColumnsList()?.children.length > 0;
    wrapper.classList.toggle("hidden", !hasHiddenItems);
  }

  updatePerPage(event) {
    event.preventDefault();

    const {
      perPage,
      arModelName,
      routeName,
      mountPath,
      associatedArModelName,
    } = event.currentTarget.dataset;

    const body = new URLSearchParams();
    body.append("cm_index_preference[per_page]", perPage);
    body.append("cm_index_preference[ar_model_name]", arModelName || "");
    body.append(
      "cm_index_preference[associated_ar_model_name]",
      associatedArModelName || "",
    );

    const csrfToken = document.querySelector(
      'meta[name="csrf-token"]',
    )?.content;

    fetch(`${mountPath}/${routeName}/cm_index_preference`, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        ...(csrfToken ? { "X-CSRF-Token": csrfToken } : {}),
      },
      body,
    })
      .then(() => {
        const url = new URL(window.location.href);
        url.searchParams.set("page", "1");
        url.searchParams.set("per_page", perPage);
        window.location.href = url;
      })
      .catch((error) => {
        console.error("Error fetching data:", error);
      });
  }

  searchColumns() {
    const searchText = this.searchInput.value.toLowerCase();
    const items = this.element.querySelectorAll(
      "[data-section='cm-index-preference-item']",
    );

    items.forEach((item) => {
      const name = item
        .querySelector("[data-section='cm-index-preference-item-name']")
        .textContent.toLowerCase();
      item.style.display =
        name.includes(searchText) || searchText === "" ? "" : "none";
    });
  }

  showReset() {
    this.setHidden("cm-index-preference-manage-view", true);
    this.setHidden("cm-index-preference-manage-title", true);
    this.setHidden("cm-index-preference-confirm-view", false);
    this.setHidden("cm-index-preference-confirm-title", false);
  }

  cancelReset() {
    this.setHidden("cm-index-preference-confirm-view", true);
    this.setHidden("cm-index-preference-confirm-title", true);
    this.setHidden("cm-index-preference-manage-view", false);
    this.setHidden("cm-index-preference-manage-title", false);
  }

  resetModal() {
    this.cancelReset();
  }

  setHidden(section, hidden) {
    const element = this.element.querySelector(`[data-section="${section}"]`);
    if (element) {
      element.classList.toggle("hidden", hidden);
    }
  }
}
