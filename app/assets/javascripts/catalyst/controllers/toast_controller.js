import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    bootstrap.Toast.getOrCreateInstance(this.element, {
      autohide: true,
      delay: 3000,
    }).show();
  }
}
