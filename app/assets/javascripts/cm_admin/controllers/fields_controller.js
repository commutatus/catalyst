import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible", "cmFilter"];
  static values = {
    url: String,
    paramPrefix: { type: String, default: "cm_pf" }
  };

  connect() {
    this.cmFilterTargets.forEach((filterField) => {
      if (filterField.value) {
        this.updateUrlParams(filterField);
      }
    });

    this.cmVisibleTargets.forEach((visibleField) => {
      this.hideCmElement(visibleField);
    });

    const hideFields = this.element.querySelectorAll(
      '[data-action*="->fields#hide"]'
    );
    hideFields.forEach((field) => {
      this.hide({ target: field });
    });

    const showFields = this.element.querySelectorAll(
      '[data-action*="->fields#show"]'
    );
    showFields.forEach((field) => {
      this.show({ target: field });
    });
  }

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
      targetIds = inputElement.dataset.cmVisibleId.split(" ");
      targetElements = this.cmVisibleTargets;
    } else {
      targetIds = inputElement.dataset.cmHiddenId.split(" ");
      targetElements = this.cmHiddenTargets;
    }
    if (!targetIds) return;

    const toggleValue = inputElement.dataset.cmToggleValue;
    const toggleValues = JSON.parse(
      inputElement.dataset.cmToggleValues || "{}"
    );

    const targetFields = targetElements.filter((targetElement) =>
      targetIds.includes(targetElement.dataset.cmId)
    );

    if (!targetFields || targetFields.length === 0) return;

    const isCheckbox = inputElement.type === "checkbox";

    targetFields.forEach((targetField) => {
      const valueToMatch =
        toggleValues[targetField.dataset.cmId] || toggleValue;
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
      this.showCmElement(element);
      this.updateRequiredStatus(element, true);
    } else {
      this.hideCmElement(element);
      this.updateRequiredStatus(element, false);
    }
  }

  hideCmElement(element) {
    const hideClass = element.dataset.toggleCmClass || "row";
    element.closest(`.${hideClass}`)?.classList?.add("hidden");
  }

  showCmElement(element) {
    const showClass = element.dataset.toggleCmClass || "row";
    element.closest(`.${showClass}`)?.classList?.remove("hidden");
  }

  updateRequiredStatus(element, isVisible) {
    const input = element.querySelector("input, select, textarea") || element;
    const shouldBeRequired = isVisible && input.dataset.cmRequired === "true";
    const row = element.closest(".row");
    const label = row ? row.querySelector("label") : null;
    if (shouldBeRequired) {
      input.setAttribute("required", "required");
      input.classList.add("required");
      if (label) {
        label.classList.add("required-label");
      }
    } else {
      input.removeAttribute("required");
      input.classList.remove("required");
      if (label) {
        label.classList.remove("required-label");
      }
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
    const sourceId = sourceField.dataset.cmId || sourceField.id;

    return this.cmFilterTargets.filter((target) => {
      const hasDependency =
        target.dataset.cmDependsOn &&
        target.dataset.cmDependsOn.split(" ").includes(sourceId);

      if (target === sourceField) {
        return false;
      }

      return hasDependency;
    });
  }

  updateUrlParams(field) {
    const value = field.value;

    let baseName = field.dataset.cmId || field.id || field.getAttribute("name");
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
    const helperMethod = field.dataset.cmHelperMethod;
    if (!helperMethod) return;

    const targetUrl = field.dataset.targetUrl;
    let url;

    if (targetUrl) {
      url = new URL(targetUrl, window.location.origin);
    } else {
      url = new URL(
        window.cmAdminConfig.mountPath + "/requests/options",
        window.location.origin
      );
    }

    const currentParams = new URLSearchParams(window.location.search);
    for (const [key, value] of currentParams.entries()) {
      url.searchParams.set(key, value);
    }

    const sourceId = sourceField.dataset.cmId || sourceField.id;
    const sourceValue = sourceField.value;
    if (sourceId && sourceValue) {
      url.searchParams.set("parent_field", sourceId);
      url.searchParams.set("parent_value", sourceValue);
    }

    fetch(url, {
      headers: {
        Accept: "application/json",
        "Content-Type": "application/json",
        "X-CM-Helper-Method": helperMethod
      }
    })
      .then((response) => {
        if (!response.ok) {
          throw new Error(
            `Server returned ${response.status}: ${response.statusText}`
          );
        }
        const contentType = response.headers.get("content-type");
        if (contentType && contentType.includes("application/json")) {
          return response.json();
        } else {
          console.warn(`Response is not JSON: ${contentType}`);
          throw new Error("Invalid response format - expected JSON");
        }
      })
      .then((data) => {
        this.populateOptions(field, data);
      })
      .catch((error) => {
        console.error(`Error updating ${field.id}:`, error);
        field.innerHTML = "";
        const placeholderOption = document.createElement("option");
        placeholderOption.value = "";
        placeholderOption.textContent = "Error loading options";
        field.appendChild(placeholderOption);
      });
  }

  populateOptions(field, options) {
    if (!Array.isArray(options)) {
      console.error(`Options for ${field.id} is not an array:`, options);
      return;
    }
    if (!field.tomselect) {
      console.error(`TomSelect instance not found for ${field.id}`);
      return;
    }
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
          console.warn(`Invalid value for option:`, option);
          return null;
        }
        
        if (text === undefined || text === null) {
          console.warn(`Invalid text for option:`, option);
          return null;
        }
        
        const safeValue = value.toString();
        const safeText = text.toString();
        
        if (safeValue === "" || safeText === "") {
          console.warn(`Empty value or text for option:`, option);
          return null;
        }
        
        return { value: safeValue, text: safeText };
      })
      .filter(option => option !== null); // Remove invalid options
    
    if (tomSelectOptions.length === 0) {
      console.warn(`No valid options to populate for ${field.id}`);
      return;
    }
    
    field.tomselect.addOptions(tomSelectOptions);
    field.tomselect.refreshOptions(false);
    $(field).trigger("change");
  }
}
