import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["list", "remove", "confirm"];

  showList() {
    this.listTarget.hidden = false;
    this.removeTarget.hidden = true;
    this.removeTarget.reset();
    this.toggleConfirm();
  }

  showRemove() {
    this.listTarget.hidden = true;
    this.removeTarget.hidden = false;
  }

  toggleConfirm() {
    this.confirmTarget.disabled =
      !this.removeTarget.querySelector("input:checked");
  }
}
