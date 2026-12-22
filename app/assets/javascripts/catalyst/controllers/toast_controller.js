import { Controller } from "@hotwired/stimulus";

const DEFAULT_DELAY_MS = 3000;

export default class extends Controller {
  connect() {
    // autohide stays Bootstrap's default (true) so data-bs-autohide="false" can turn it off.
    const delay = Number(this.element.dataset.bsDelay) || DEFAULT_DELAY_MS;
    bootstrap.Toast.getOrCreateInstance(this.element, { delay }).show();
  }
}
