import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible"];

  connect() {
    $("select.select-2").on("select2:select", function () {
      let event = new Event("change", { bubbles: true });
      this.dispatchEvent(event);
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
    element.closest(`.${hideClass}`).classList.add("hidden");
  }

  showCmElement(element) {
    const showClass = element.dataset.toggleCmClass || "row";
    element.closest(`.${showClass}`).classList.remove("hidden");
  }

  updateRequiredStatus(element, isVisible) {
    const input = element.querySelector('input, select, textarea') || element;
    const shouldBeRequired = isVisible && input.dataset.cmRequired === 'true';
    const row = element.closest('.row');
    const label = row ? row.querySelector('label') : null;
    if (shouldBeRequired) {
      input.setAttribute('required', 'required');
      input.classList.add('required');
      if (label) {
        label.classList.add('required-label');
      }
    } else {
      input.removeAttribute('required');
      input.classList.remove('required');
      if (label) {
        label.classList.remove('required-label');
      }
    }
  }
}
