import { Controller } from "@hotwired/stimulus";

import { setComboboxOptions } from "catalyst/controllers/select_controller";

const TEXTUAL_INPUT_SELECTOR =
  'textarea, input:not([type="checkbox"]):not([type="radio"]):not([type="button"]):not([type="submit"]):not([type="reset"])';

export default class extends Controller {
  static targets = ["ctHidden", "ctVisible", "ctFilter"];
  static values = {
    url: String,
    paramPrefix: { type: String, default: "ct_pf" },
  };

  connect() {
    this.ctFilterTargets.forEach((filterField) => {
      if (filterField.value) {
        this.updateUrlParams(filterField);
      }
    });

    this.ctVisibleTargets.forEach((visibleField) => {
      this.hideCtElement(visibleField);
    });

    const hideFields = this.element.querySelectorAll(
      '[data-action*="->fields#hide"]',
    );
    hideFields.forEach((field) => {
      this.hide({ target: field });
    });

    const showFields = this.element.querySelectorAll(
      '[data-action*="->fields#show"]',
    );
    showFields.forEach((field) => {
      this.show({ target: field });
    });

    this.element.addEventListener("input", this.debouncedInputFilter);
  }

  disconnect() {
    this.element.removeEventListener("input", this.debouncedInputFilter);
  }

  debouncedInputFilter = (event) => {
    const field = event.target;
    if (
      !field.matches?.(
        `${TEXTUAL_INPUT_SELECTOR}[data-action*="->fields#filter"]`,
      )
    )
      return;
    clearTimeout(this.filterTimeout);
    this.filterTimeout = setTimeout(() => this.filter(event), 300);
  };

  hide(event) {
    this.toggle(event, "hide");
  }

  show(event) {
    this.toggle(event, "show");
  }

  toggle(event, method) {
    if (!event) {
      return;
    }

    const inputElement = event.target;
    let targetIds, targetElements;
    if (method === "show") {
      targetIds = inputElement.dataset.ctVisibleId.split(" ");
      targetElements = this.ctVisibleTargets;
    } else {
      targetIds = inputElement.dataset.ctHiddenId.split(" ");
      targetElements = this.ctHiddenTargets;
    }
    if (!targetIds) return;

    const toggleValue = inputElement.dataset.ctToggleValue;
    const toggleValues = JSON.parse(
      inputElement.dataset.ctToggleValues || "{}",
    );

    const targetFields = targetElements.filter((targetElement) =>
      targetIds.includes(targetElement.dataset.ctId),
    );

    if (!targetFields || targetFields.length === 0) return;

    const isCheckbox = inputElement.type === "checkbox";

    targetFields.forEach((targetField) => {
      const valueToMatch =
        toggleValues[targetField.dataset.ctId] || toggleValue;
      let isMatch = null;
      if (isCheckbox) {
        isMatch = inputElement.checked;
      } else {
        isMatch = valueToMatch === inputElement.value;
      }
      const showElement = method === "show" ? isMatch : !isMatch;
      this.handleElementToggle(targetField, showElement);
    });
  }

  handleElementToggle(element, showElement) {
    if (showElement) {
      this.showCtElement(element);
      this.updateRequiredStatus(element, true);
    } else {
      this.hideCtElement(element);
      this.updateRequiredStatus(element, false);
    }
  }

  hideCtElement(element) {
    const hideClass = element.dataset.toggleCtClass || "row";
    element.closest(`.${hideClass}`)?.classList?.add("hidden");
  }

  showCtElement(element) {
    const showClass = element.dataset.toggleCtClass || "row";
    element.closest(`.${showClass}`)?.classList?.remove("hidden");
  }

  updateRequiredStatus(element, isVisible) {
    const inputs = element.matches("input, select, textarea")
      ? [element]
      : Array.from(element.querySelectorAll("input, select, textarea"));
    if (inputs.length === 0) inputs.push(element);

    const row = element.closest(".row");
    const label = row ? row.querySelector("label") : null;
    let anyRequired = false;

    inputs.forEach((input) => {
      const shouldBeRequired = isVisible && input.dataset.ctRequired === "true";
      if (shouldBeRequired) {
        anyRequired = true;
        input.setAttribute("required", "required");
        input.classList.add("required");
      } else {
        input.removeAttribute("required");
        input.classList.remove("required");
      }
    });

    if (label) {
      label.classList.toggle("required-label", anyRequired);
    }
  }

  filter(event) {
    const sourceField = event.target;
    this.updateUrlParams(sourceField);
    const dependentFields = this.getDependentFields(sourceField);

    if (dependentFields.length > 0) {
      dependentFields.forEach((field) => {
        this.updateDependentField(field, sourceField);
      });
    }
  }

  getDependentFields(sourceField) {
    const sourceId = sourceField.dataset.ctId || sourceField.id;

    return this.ctFilterTargets.filter((target) => {
      const hasDependency =
        target.dataset.ctDependsOn &&
        target.dataset.ctDependsOn.split(" ").includes(sourceId);

      if (target === sourceField) {
        return false;
      }

      return hasDependency;
    });
  }

  updateUrlParams(field) {
    const value = field.value;

    let baseName = field.dataset.ctId || field.id || field.getAttribute("name");
    if (baseName && baseName.includes("[")) {
      const match = baseName.match(/\[(.*?)\]/);
      if (match && match[1]) {
        baseName = match[1];
      } else {
        baseName = baseName.split("[")[0];
      }
    }
    const paramName = `${this.paramPrefixValue}[${baseName}]`;

    const url = new URL(window.location.href);
    if (value) {
      url.searchParams.set(paramName, value);
    } else {
      url.searchParams.delete(paramName);
    }

    window.history.replaceState({}, "", url);
  }

  updateDependentField(field, sourceField) {
    const helperMethod = field.dataset.ctHelperMethod;
    if (!helperMethod) return;

    const targetUrl = field.dataset.targetUrl;
    let url;

    if (targetUrl) {
      url = new URL(targetUrl, window.location.origin);
    } else {
      url = new URL(
        `${window.catalystConfig.mountPath}/requests/options`,
        window.location.origin,
      );
    }

    const currentParams = new URLSearchParams(window.location.search);
    for (const [key, value] of currentParams.entries()) {
      url.searchParams.set(key, value);
    }

    const sourceId = sourceField.dataset.ctId || sourceField.id;
    const sourceValue = sourceField.value;
    if (sourceId && sourceValue) {
      url.searchParams.set("parent_field", sourceId);
      url.searchParams.set("parent_value", sourceValue);
    }

    fetch(url, {
      headers: {
        Accept: "application/json",
        "Content-Type": "application/json",
        "X-CT-Helper-Method": helperMethod,
      },
    })
      .then((response) => {
        if (!response.ok) {
          throw new Error(
            `Server returned ${response.status}: ${response.statusText}`,
          );
        }
        const contentType = response.headers.get("content-type");
        if (contentType && contentType.includes("application/json")) {
          return response.json();
        }
        console.warn(`Response is not JSON: ${contentType}`);
        throw new Error("Invalid response format - expected JSON");
      })
      .then((data) => {
        const selectController =
          this.application.getControllerForElementAndIdentifier(
            field,
            "select",
          );
        if (selectController) {
          selectController.populateOptions(field, data);
        } else {
          console.error(`Select controller not found for field ${field.id}`);
        }
      })
      .catch((error) => {
        console.error(`Error updating ${field.id}:`, error);
        if (field.matches(".combobox-toggle")) setComboboxOptions(field, []);
      });
  }
}
