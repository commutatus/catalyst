import { Controller } from "@hotwired/stimulus";

import { enter, leave } from "catalyst/utils/motion";

// Shows and hides its `content` target (the element itself if there is none)
// with a shared motion preset, toggling the `hidden` attribute around it.
//
//   div[data-controller="motion" data-motion-preset-value="slide-down"]
//     button[data-action="motion#toggle"] Details
//     div[data-motion-target="content" hidden] …
export default class extends Controller {
  static targets = ["content"];
  static values = { preset: { type: String, default: "fade" } };

  show() {
    const element = this.content;
    this.closing = false;
    element.hidden = false;
    enter(element, this.presetValue);
  }

  async hide() {
    const element = this.content;
    this.closing = true;
    if (await leave(element, this.presetValue)) {
      this.closing = false;
      element.hidden = true;
    }
  }

  toggle() {
    if (this.isOpen) this.hide();
    else this.show();
  }

  // Closing counts as closed, so toggling mid-close reopens.
  get isOpen() {
    return !this.content.hidden && !this.closing;
  }

  get content() {
    return this.hasContentTarget ? this.contentTarget : this.element;
  }
}
