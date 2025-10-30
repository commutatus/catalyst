import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["select"];
  static values = {
    fetchUrl: String,
    valueField: { type: String, default: "id" },
    labelField: { type: String, default: "title" },
    searchField: { type: String, default: "title" }
  };

  connect() {
    this.initializeTomSelect();
  }

  disconnect() {
    if (this.tomSelectInstance) {
      this.tomSelectInstance.destroy();
    }
  }

  initializeTomSelect() {
    const isTomSelectFetch =
      this.element.classList.contains("tom-select-fetch");
    const isSelectElement =
      this.element.tagName === "SELECT" &&
      this.element.dataset.controller === "select";

    if (!isTomSelectFetch && !isSelectElement) {
      return;
    }

    const config = {
      valueField: this.valueFieldValue,
      labelField: this.labelFieldValue,
      searchField: this.searchFieldValue,
      plugins: this.getPlugins()
    };

    if (this.hasFetchUrlValue) {
      config.load = this.loadOptions.bind(this);
      config.onDropdownOpen = this.onDropdownOpen.bind(this);
    }
    if (!this.element.multiple) {
      config.allowEmptyOption = true;
      config.plugins.push("clear_button");
    }

    if (!this.element.tomselect) {
      this.tomSelectInstance = new TomSelect(this.element, config);
    }
  }

  getPlugins() {
    const plugins = ["dropdown_input"];

    if (this.element.multiple) {
      plugins.push("remove_button");
    }

    return plugins;
  }

  loadOptions(query, callback) {
    const url = `${this.fetchUrlValue}?query=${encodeURIComponent(query)}`;

    fetch(url)
      .then((response) => response.json())
      .then((data) => {
        callback(data);
      })
      .catch((error) => {
        console.error("Error fetching select data for ", this.element, error);
        callback();
      });
  }

  onDropdownOpen() {
    if (this.tomSelectInstance.optionsLoaded) return;

    fetch(this.fetchUrlValue)
      .then((response) => response.json())
      .then((data) => {
        this.tomSelectInstance.addOptions(data);
        this.tomSelectInstance.optionsLoaded = true;
        this.tomSelectInstance.refreshOptions(false);
      })
      .catch(() => {
        console.error("Error loading options");
      });
  }
}
