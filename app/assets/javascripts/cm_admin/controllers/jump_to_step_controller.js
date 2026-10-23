import { Controller } from "@hotwired/stimulus";

// Step jumps submit the progressive form with a target_step so the server
// renders the requested step in place. A plain navigation would re-render the
// form and replace the draft, wiping the wizard state.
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
