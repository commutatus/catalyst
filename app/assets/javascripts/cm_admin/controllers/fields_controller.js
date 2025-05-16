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

    this.toggle(inputElement)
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

    targetFields.forEach((targetField) => {
      // check if input field is a checkbox then use checked value
      var showElement = false;
      if (inputElement.type === "checkbox") {
        var showElement = inputElement.checked;
      } else {
        const valueToMatch =
        toggleValues[targetField.dataset.cmId] || toggleValue;
        const isMatch = valueToMatch === inputElement.value;
        var showElement = method === "show" ? isMatch : !isMatch;
      }
      
      this.handleElementToggle(targetField, showElement);
    });
  }

  handleElementToggle(element, showElement) {
    if (showElement) {
      this.showCmElement(element);
    } else {
      this.hideCmElement(element);
    }
  }

  hideCmElement(element) {
    element.closest(".row").classList.add("hidden");
  }

  showCmElement(element) {
    element.closest(".row").classList.remove("hidden");
  }
}
