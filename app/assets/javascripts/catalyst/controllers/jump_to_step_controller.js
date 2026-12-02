import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static values = {
    index: Number,
  };

  go(event) {
    event.preventDefault();
    const form =
      this.element.closest("form") ||
      document.querySelector("[data-ct-progressive-form]");
    if (!form) return;
    let target = form.querySelector('input[name="target_step"]');
    if (!target) {
      target = document.createElement("input");
      target.type = "hidden";
      target.name = "target_step";
      form.appendChild(target);
    }
    target.value = this.indexValue;
    form.requestSubmit();
  }
}
