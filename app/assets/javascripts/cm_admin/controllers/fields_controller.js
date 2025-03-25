import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["hidden", "visible"];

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
    const toggleValue = trigger.dataset.toggleValue;
    if (!trigger.dataset.hiddenId) return;

    const hiddenIds = trigger.dataset.hiddenId.split(" ");
    let toggleValues = {};
    if (
      trigger.dataset.toggleValues !== undefined &&
      trigger.dataset.toggleValues !== null
    ) {
      toggleValues = JSON.parse(trigger.dataset.toggleValues);
    }

    const hiddenFields = this.hiddenTargets.filter((hidden) =>
      hiddenIds.includes(hidden.dataset.id)
    );
    if (!hiddenFields || hiddenFields.length === 0) return;

    hiddenFields.forEach((hiddenField) => {
      const valueToMatch = toggleValues[hiddenField.dataset.id] || toggleValue;
      if (trigger.value === valueToMatch) {
        this.hideCmElement(hiddenField);
      } else {
        this.showCmElement(hiddenField);
      }
    });
  }

  show(event) {
    this.visibleTargets.forEach((visibleField) => {
      this.hideCmElement(visibleField);
    });
    if (!event) {
      return;
    }
    const trigger = event.target;
    const toggleValue = trigger?.dataset?.toggleValue;
    if (!trigger.dataset.visibleId) return;

    const visibleIds = trigger.dataset.visibleId.split(" ");

    let toggleValues = {};
    if (
      trigger.dataset.toggleValues !== undefined &&
      trigger.dataset.toggleValues !== null
    ) {
      toggleValues = JSON.parse(trigger.dataset.toggleValues);
    }

    const visibleFields = this.visibleTargets.filter((visible) =>
      visibleIds.includes(visible.dataset.id)
    );
    if (!visibleFields || visibleFields.length === 0) return;

    visibleFields.forEach((visibleField) => {
      const valueToMatch = toggleValues[visibleField.dataset.id] || toggleValue;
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
