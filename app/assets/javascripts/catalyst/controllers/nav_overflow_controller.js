import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

export default class extends Controller {
  connect() {
    this.instance = bootstrap.NavOverflow.getOrCreateInstance(this.element);
  }

  disconnect() {
    this.instance?.dispose();
  }
}
