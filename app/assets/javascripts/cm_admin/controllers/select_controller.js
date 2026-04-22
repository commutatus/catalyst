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

    if (!this.hasOptionsUrlValue) {
      if (window.cmSelect) {
        window.cmSelect(this.element);
        this.tomSelectInstance = this.element.tomselect;
      }
      return;
    }

    if (this.hasOptionsUrlValue) {
      if (!this.optionsUrlValue || typeof this.optionsUrlValue !== "string") {
        return;
      }

      try {
        window.cmSelect(this.element, {
          url: this.optionsUrlValue,
          disableLocalSearch: true,
          onError: (error) => {
            this.showErrorMessage("Failed to load options");
            this.clearSelectValue();
          },
          onSuccess: (data) => {
            this.element.tomselect.clearOptions();
            if (!Array.isArray(data)) {
              this.showErrorMessage("Invalid data format received");
              this.clearSelectValue();
            } else if (data.length === 0) {
              this.showErrorMessage("No options available");
              this.clearSelectValue();
            } else {
              const currentValue = this.element.value;
              this.clearSelectValue(false);
              const validOption = data.find(
                (option) =>
                  option &&
                  option.id !== null &&
                  option.id !== undefined &&
                  option.id.toString() === currentValue.toString()
              );

              if (validOption) {
                if (this.element.tomselect) {
                  this.element.tomselect.setValue(validOption.id.toString());
                } else {
                  this.element.value = validOption.id.toString();
                }
                this.element.dispatchEvent(
                  new Event("change", { bubbles: true })
                );
              }
            }
          }
        });
        this.tomSelectInstance = this.element.tomselect;
      } catch (error) {
        this.showErrorMessage("Failed to initialize select dropdown");
        this.clearSelectValue();
      }
    }
  }

  showErrorMessage(message) {
    let errorElement =
      this.element.parentNode.querySelector(".cm-select-error");

    if (!errorElement) {
      errorElement = document.createElement("div");
      errorElement.className = "cm-select-error text-danger small mt-1";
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
    this.element.value = "";

    if (this.element.tomselect) {
      this.element.tomselect.clear();
    }

    if (triggerChange) {
      this.element.dispatchEvent(new Event("change", { bubbles: true }));
    }
  }

  populateOptions(field, options) {
    if (!Array.isArray(options)) {
      console.error(
        `Options for ${field.id || "unknown field"} is not an array:`,
        options
      );
      return;
    }
    if (!field.tomselect) {
      console.error(
        `TomSelect instance not found for ${field.id || "unknown field"}`
      );
      return;
    }

    field.tomselect.clear();
    field.tomselect.clearOptions();

    const tomSelectOptions = options
      .map((option) => {
        let text, value;

        if (Array.isArray(option)) {
          [text, value] = option;
        } else if (typeof option === "object" && option !== null) {
          text = option.text || option.name || option.label;
          value = option.value || option.id;
        } else {
          text = option;
          value = option;
        }

        if (value === undefined || value === null) {
          console.warn(
            `Invalid value for option in field ${field.id || "unknown"}:`,
            option
          );
          return null;
        }

        if (text === undefined || text === null) {
          console.warn(
            `Invalid text for option in field ${field.id || "unknown"}:`,
            option
          );
          return null;
        }

        const safeValue = value.toString();
        const safeText = text.toString();

        if (safeValue === "" || safeText === "") {
          console.warn(
            `Empty value or text for option in field ${field.id || "unknown"}:`,
            option
          );
          return null;
        }

        return { value: safeValue, text: safeText };
      })
      .filter((option) => option !== null); // Remove invalid options

    if (tomSelectOptions.length === 0) {
      field.dispatchEvent(new Event("change", { bubbles: true }));
      return;
    }

    field.tomselect.addOptions(tomSelectOptions);
    field.tomselect.refreshOptions(false);
    field.dispatchEvent(new Event("change", { bubbles: true }));
  }
}
