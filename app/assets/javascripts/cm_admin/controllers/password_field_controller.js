import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "icon"];

  connect() {
    this.isVisible = false;
    this.inputTarget.type = "password";
  }

  toggle() {
    this.isVisible = !this.isVisible;

    if (this.isVisible) {
      this.inputTarget.type = "text";
      this.iconTarget.classList.remove("fa-eye");
      this.iconTarget.classList.add("fa-eye-slash");
    } else {
      this.inputTarget.type = "password";
      this.iconTarget.classList.remove("fa-eye-slash");
      this.iconTarget.classList.add("fa-eye");
    }
  }
}
