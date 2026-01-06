import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["popup"];

  profilePopupToggle(event) {
    event.preventDefault();
    event.stopPropagation();

    if (!this.hasPopupTarget) return;
    this.popupTarget.classList.toggle("hidden");
  }

  closeIfOutside(event) {
    if (!this.hasPopupTarget) return;
    if (this.popupTarget.classList.contains("hidden")) return;

    if (this.element.contains(event.target)) return;
    this.popupTarget.classList.add("hidden");
  }
}
