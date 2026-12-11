import { Controller } from "@hotwired/stimulus";

// Shows a toast as soon as it is on the page: rendered with the layout from
// the flash, or sent by a Turbo Stream.
export default class extends Controller {
  connect() {
    bootstrap.Toast.getOrCreateInstance(this.element, {
      autohide: true,
      delay: 3000,
    }).show();
  }
}
