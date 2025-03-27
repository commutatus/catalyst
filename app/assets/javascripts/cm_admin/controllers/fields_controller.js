import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible"];

  connect() {
    $("select.select-2").on("select2:select", function () {
      let event = new Event("change", { bubbles: true });
      this.dispatchEvent(event);
    });

    this.hide();
    this.show();
  }

  hide(event) {
    if (!event) {
      return;
    }
    const trigger = event.target;
    const toggleValue = trigger.dataset.cmToggleValue;
    if (!trigger.dataset.cmHiddenId) return;

    const hiddenIds = trigger.dataset.cmHiddenId.split(" ");
    let toggleValues = {};
    if (
      trigger.dataset.cmToggleValues !== undefined &&
      trigger.dataset.cmToggleValues !== null
    ) {
      toggleValues = JSON.parse(trigger.dataset.cmToggleValues);
    }

    const hiddenFields = this.cmHiddenTargets.filter((hidden) =>
      hiddenIds.includes(hidden.dataset.cmId)
    );

    if (!hiddenFields || hiddenFields.length === 0) return;

    hiddenFields.forEach((hiddenField) => {
      const valueToMatch =
        toggleValues[hiddenField.dataset.cmId] || toggleValue;
      if (trigger.value === valueToMatch) {
        this.hideCmElement(hiddenField);
      } else {
        this.showCmElement(hiddenField);
      }
    });
  }

  show(event) {
    this.cmVisibleTargets.forEach((visibleField) => {
      this.hideCmElement(visibleField);
    });
    if (!event) {
      return;
    }
    const trigger = event.target;
    const toggleValue = trigger.dataset.cmToggleValue;
    if (!trigger.dataset.cmVisibleId) return;

    const visibleIds = trigger.dataset.cmVisibleId.split(" ");
    let toggleValues = {};
    if (
      trigger.dataset.cmToggleValues !== undefined &&
      trigger.dataset.cmToggleValues !== null
    ) {
      toggleValues = JSON.parse(trigger.dataset.cmToggleValues);
    }
    const visibleFields = this.cmVisibleTargets.filter((visible) =>
      visibleIds.includes(visible.dataset.cmId)
    );

    if (!visibleFields || visibleFields.length === 0) return;

    visibleFields.forEach((visibleField) => {
      const valueToMatch =
        toggleValues[visibleField.dataset.cmId] || toggleValue;
      if (trigger.value === valueToMatch) {
        this.showCmElement(visibleField);
      } else {
        this.hideCmElement(visibleField);
      }
    });
  }

  hideCmElement(element) {
    element.closest(".row").classList.add("hidden");
  }

  showCmElement(element) {
    element.closest(".row").classList.remove("hidden");
  }
}
