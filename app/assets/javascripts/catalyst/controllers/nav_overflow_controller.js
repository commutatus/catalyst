import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";

export default class extends Controller {
  connect() {
    this.instance = bootstrap.NavOverflow.getOrCreateInstance(this.element);
    this.recalculate = () => this.instance?.update();

    // Icon kits (e.g. FontAwesome swapping <i> for <svg>) and webfonts can widen
    // items after NavOverflow's first measure; its ResizeObserver only watches
    // the wrapper's own box, so recalculate when link contents or fonts settle.
    this.mutationObserver = new MutationObserver(this.recalculate);
    this.element
      .querySelectorAll(".nav > .nav-item > .nav-link")
      .forEach((link) =>
        this.mutationObserver.observe(link, {
          childList: true,
          subtree: true,
          characterData: true,
        }),
      );
    document.fonts?.ready.then(this.recalculate);
    window.addEventListener("load", this.recalculate);
  }

  disconnect() {
    this.mutationObserver?.disconnect();
    window.removeEventListener("load", this.recalculate);
    this.instance?.dispose();
    this.instance = null;
  }
}
