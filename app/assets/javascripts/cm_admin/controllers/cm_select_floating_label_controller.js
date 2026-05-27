import { Controller } from "@hotwired/stimulus";

// Floating label controller for cm-select in nested tables
// Manages active (dropdown open) and has-value (selection made) states
export default class extends Controller {
  connect() {
    this._bindEvents();
    this._updateHasValue();
  }

  disconnect() {
    this._unbindEvents();
  }

  _bindEvents() {
    // Listen for clicks on the cm-select trigger
    this.element.addEventListener("click", this._handleClick.bind(this));

    // Listen for selection changes
    const select = this.element.querySelector("select");
    if (select) {
      select.addEventListener("change", this._updateHasValue.bind(this));
    }

    // Close when clicking outside
    this._outsideClickHandler = (e) => {
      if (!this.element.contains(e.target)) {
        this.element.classList.remove("active");
      }
    };
    document.addEventListener("click", this._outsideClickHandler);
  }

  _unbindEvents() {
    document.removeEventListener("click", this._outsideClickHandler);
  }

  _handleClick(e) {
    // Toggle active when clicking the trigger
    const trigger = e.target.closest(".cm-select-trigger");
    if (trigger) {
      this.element.classList.toggle("active");
    }
  }

  _updateHasValue() {
    const select = this.element.querySelector("select");
    if (!select) return;

    const hasValue = Array.from(select.options).some(
      (o) => o.selected && o.value !== "",
    );
    this.element.classList.toggle("has-value", hasValue);
  }
}
