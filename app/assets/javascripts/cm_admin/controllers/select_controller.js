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

      try {
        window.cmSelect(this.element, { 
          url: this.optionsUrlValue,
          onError: (error) => {
            this.showErrorMessage(`Failed to load options`);
          },
          onSuccess: (data) => {
            if (!Array.isArray(data)) {
              this.showErrorMessage(`Invalid data format received`);
            } else if (data.length === 0) {
              this.showErrorMessage(`No options available`);
            }
          }
        });
      } catch (error) {
        this.showErrorMessage(`Failed to initialize select dropdown`);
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
}
