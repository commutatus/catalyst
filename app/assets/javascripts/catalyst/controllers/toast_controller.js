import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    // autohide stays Bootstrap's default (true) so data-bs-autohide="false" can turn it off.
    bootstrap.Toast.getOrCreateInstance(this.element, { delay: 3000 }).show();
  }
}
