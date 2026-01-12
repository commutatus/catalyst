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

    if (this.hasOptionsUrlValue) {
      if (!this.optionsUrlValue || typeof this.optionsUrlValue !== "string") {
        return;
      }

      // Initialize TomSelect directly without cm_pf
      const settings = {
        plugins: ["dropdown_input"],
        valueField: "id",
        labelField: "title",
        searchField: "title",
        load: (query, callback) => {
          const url = `${this.optionsUrlValue}?search=${encodeURIComponent(query)}`;
          fetch(url)
            .then(response => response.json())
            .then(data => {
              // Basic validation
              if (!Array.isArray(data)) {
                console.warn("Expected array but received:", typeof data);
                callback([]);
                return;
              }
              // Filter valid items
              const validData = data.filter(item => 
                item && 
                typeof item === 'object' && 
                item.id != null && 
                item.title != null
              );
              callback(validData);
            })
            .catch(error => {
              console.error("Error fetching options:", error);
              callback();
            });
        }
      };

      if (this.element.multiple) {
        settings.plugins.push("remove_button");
      } else {
        settings.allowEmptyOption = false;
        settings.placeholder = this.element.dataset.tomSelectPlaceholder;
        settings.plugins.push("clear_button");
      }

      try {
        new TomSelect(this.element, settings);
      } catch (error) {
        console.error("Failed to initialize TomSelect:", error);
        this.showErrorMessage("Failed to initialize select dropdown");
      }
    }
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

  clearSelectValue(triggerChange = true) {
    this.element.value = '';
    
    if (this.element.tomselect) {
      this.element.tomselect.clear();
    }
    
    if (triggerChange) {
      this.element.dispatchEvent(new Event('change', { bubbles: true }));
    }
  }
}
