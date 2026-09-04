import { Controller } from "@hotwired/stimulus";
import { getParamsAsObject } from "./filter_controller";

export default class extends Controller {
  static targets = [
    "list",
    "searchInput",
    "filterParams",
    "sortParams",
    "nameInput"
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

  captureCurrentView() {
    const viewParams = getParamsAsObject(window.location.search);

    this.filterParamsTarget.value = JSON.stringify(viewParams.filters || {});
    this.sortParamsTarget.value = JSON.stringify(viewParams.sort || {});

    if (this.hasNameInputTarget) {
      this.nameInputTarget.value = "";
      this.nameInputTarget.focus();
    }
  }
}
