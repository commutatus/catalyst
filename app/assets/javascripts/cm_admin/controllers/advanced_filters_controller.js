import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

const CONDITION_SELECTOR = '[data-advanced-filters-target="condition"]';
const CONNECTOR_SELECTOR = ":scope > .advanced-filters__connector";
const CONNECTOR_LABEL_SELECTOR = ".advanced-filters__connector-label";
const CONNECTOR_SELECT_SELECTOR = '[data-advanced-filters-target="connector"]';
const GROUP_SCOPE_SELECTOR =
  ".advanced-filters__group, .advanced-filters__body";

export default class extends Controller {
  static targets = [
    "conditions",
    "rootConditions",
    "condition",
    "conditionTemplate",
    "groupTemplate",
    "connector",
    "toggle"
  ];

  connect() {
    this.syncAllConnectors();
  }

  addCondition(event) {
    event.preventDefault();
    this.conditionsContainerFor(event.currentTarget)?.appendChild(
      this.conditionTemplateTarget.content.firstElementChild.cloneNode(true)
    );
    this.syncAllConnectors();
  }

  addGroup(event) {
    event.preventDefault();
    this.conditionsContainerFor(event.currentTarget)?.appendChild(
      this.groupTemplateTarget.content.firstElementChild.cloneNode(true)
    );
    this.syncAllConnectors();
  }

  remove(event) {
    event.preventDefault();
    event.currentTarget.closest(CONDITION_SELECTOR)?.remove();
    this.syncAllConnectors();
  }

  connectorChanged(event) {
    if (!event.target.matches(CONNECTOR_SELECT_SELECTOR)) return;

    const container = event.target.closest(CONDITION_SELECTOR)?.parentElement;
    if (!container) return;

    container.dataset.conjunction = event.target.value;
    this.syncConnectors(container);
  }

  clear(event) {
    event.preventDefault();
    if (!this.hasRootConditionsTarget) return;

    this.rootConditionsTarget.replaceChildren(
      this.conditionTemplateTarget.content.firstElementChild.cloneNode(true)
    );
    delete this.rootConditionsTarget.dataset.conjunction;
    this.syncAllConnectors();
  }

  apply(event) {
    event.preventDefault();
    bootstrap.Dropdown.getOrCreateInstance(this.toggleTarget).hide();
  }

  conditionsContainerFor(element) {
    return element
      .closest(GROUP_SCOPE_SELECTOR)
      ?.querySelector(":scope > .advanced-filters__conditions");
  }

  syncAllConnectors() {
    this.conditionsTargets.forEach((container) =>
      this.syncConnectors(container)
    );
  }

  syncConnectors(container) {
    const rows = Array.from(container.children).filter((element) =>
      element.matches(CONDITION_SELECTOR)
    );
    const conjunction = container.dataset.conjunction === "or" ? "or" : "and";
    const conjunctionText = conjunction === "or" ? "Or" : "And";

    rows.forEach((row, index) => {
      const connector = row.querySelector(CONNECTOR_SELECTOR);
      const label = connector?.querySelector(CONNECTOR_LABEL_SELECTOR);
      const select = connector?.querySelector(CONNECTOR_SELECT_SELECTOR);
      if (!label || !select) return;

      select.value = conjunction;

      select.hidden = index !== 1;

      if (index === 1) {
        label.classList.add("d-none");
      } else {
        label.textContent = index === 0 ? "Where" : conjunctionText;
        label.classList.remove("d-none");
      }
    });
  }
}
