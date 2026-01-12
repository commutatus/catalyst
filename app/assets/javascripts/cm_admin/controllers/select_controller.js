import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["select"];
  static values = {
    optionsUrl: String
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

    if (!this.element.id) {
      return;
    }

    if (this.element.tomselect) {
      this.element.tomselect.destroy();
    }

    let settings = {
      plugins: ["dropdown_input"]
    };

    if (this.element.multiple) {
      settings.plugins.push("remove_button");
    } else {
      settings.allowEmptyOption = false;
      settings.placeholder = this.element.dataset.tomSelectPlaceholder;
      settings.plugins.push("clear_button");
    }

    if (this.hasOptionsUrlValue) {
      if (!this.optionsUrlValue || typeof this.optionsUrlValue !== "string") {
        return;
      }

      settings.valueField = "id";
      settings.labelField = "title";
      settings.searchField = "title";

      const self = this;

      settings.onDropdownOpen = function () {
        if (this.optionsLoaded) return;
        const finalUrl = `${self.optionsUrlValue}?search=`;

        fetch(finalUrl)
          .then((response) => {
            if (!response.ok) {
              throw new Error(`HTTP ${response.status}: ${response.statusText}`);
            }
            return response.json();
          })
          .then((data) => {
            const validatedData = self.validateData(data);
            if (validatedData.length === 0) {
              return;
            }
            this.addOptions(validatedData);
            this.optionsLoaded = true;
            this.refreshOptions(false);
          })
          .catch((error) => {
            console.error("Error fetching select data:", error);
          });
      };

      settings.load = function (query, callback) {
        const finalUrl = `${self.optionsUrlValue}?search=${encodeURIComponent(query)}`;

        fetch(finalUrl)
          .then((response) => {
            if (!response.ok) {
              throw new Error(`HTTP ${response.status}: ${response.statusText}`);
            }
            return response.json();
          })
          .then((data) => {
            const validatedData = self.validateData(data);
            callback(validatedData);
          })
          .catch((error) => {
            console.error("Error fetching select data:", error);
            callback();
          });
      };
    }

    try {
      this.tomSelectInstance = new TomSelect(this.element, settings);
    } catch (error) {
      this.showErrorMessage(`Failed to initialize select dropdown`);
    }
  }

  validateData(data) {
    if (!Array.isArray(data)) {
      console.warn("Expected array but received:", typeof data);
      return [];
    }

    return data.filter(item => {
      if (!item || typeof item !== "object") {
        console.warn("Invalid item:", item);
        return false;
      }

      if (item.id === undefined || item.id === null || item.id === "") {
        console.warn("Item missing or invalid id:", item);
        return false;
      }

      if (item.title === undefined || item.title === null || item.title === "") {
        console.warn("Item missing or invalid title:", item);
        return false;
      }

      return true;
    });
  }

  showErrorMessage(message) {
    let errorElement = this.element.parentNode.querySelector('.cm-select-error');
    
    if (!errorElement) {
      errorElement = document.createElement('div');
      errorElement.className = 'cm-select-error text-danger small mt-1';
      this.element.parentNode.appendChild(errorElement);
    }
    
    errorElement.textContent = message;
    
    setTimeout(() => {
      if (errorElement.parentNode) {
        errorElement.parentNode.removeChild(errorElement);
      }
    }, 5000);
  }
}
