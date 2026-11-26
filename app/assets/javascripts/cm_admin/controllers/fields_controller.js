import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible", "cmFilter"];
  static values = {
    url: String,
    paramPrefix: { type: String, default: "cm_pf" },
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
      inputElement.dataset.cmToggleValues || "{}",
    );

    const targetFields = targetElements.filter((targetElement) =>
      targetIds.includes(targetElement.dataset.cmId),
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
    const container = this.fieldContainer(element);
    container.classList.toggle("hidden", !showElement);
    this.updateRequiredStatus(element, container, showElement);
  }

  // In table-view nested forms the field lives inside a <td>, so the
  // enclosing ".row" belongs to the section outside the row — hiding it would
  // collapse the whole nested form. Scope the lookup to this controller's
  // element and fall back to the field content inside the cell, keeping the
  // table columns aligned.
  fieldContainer(element) {
    const className = element.dataset.toggleCmClass || "row";
    const container = element.closest(`.${className}`);
    if (container && this.element.contains(container)) return container;
    return (
      element.closest(".nested-field-content") ||
      element.closest("td") ||
      element
    );
  }

  hideCmElement(element) {
    this.fieldContainer(element).classList.add("hidden");
  }

  showCmElement(element) {
    this.fieldContainer(element).classList.remove("hidden");
  }

  updateRequiredStatus(element, container, isVisible) {
    const inputs = element.matches("input, select, textarea")
      ? [element]
      : Array.from(element.querySelectorAll("input, select, textarea"));
    if (inputs.length === 0) inputs.push(element);

    const label = container.querySelector("label");
    let anyRequired = false;

    inputs.forEach((input) => {
      const shouldBeRequired = isVisible && input.dataset.cmRequired === "true";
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
        `${window.cmAdminConfig.mountPath}/requests/options`,
        window.location.origin,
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
        "X-CM-Helper-Method": helperMethod,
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
        field.innerHTML = "";
        const placeholderOption = document.createElement("option");
        placeholderOption.value = "";
        placeholderOption.textContent = "Error loading options";
        field.appendChild(placeholderOption);
      });
  }
}
