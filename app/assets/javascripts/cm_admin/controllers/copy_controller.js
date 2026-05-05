import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static toastMessage = "Copied to clipboard";

  async copy(event) {
    event.preventDefault();
    event.stopPropagation();

    const text = this.copyableText();
    if (!text) return;

    const copied = await this.writeToClipboard(text);
    if (!copied) return;

    if (typeof window.toastMessage === "function") {
      window.toastMessage(this.constructor.toastMessage, "success");
    }
  }

  copyableText() {
    const wrapper = this.element.closest(".cell-content-wrapper");
    if (!wrapper) return "";

    const copyFormat = wrapper.dataset.copyFormat;
    const fieldType = wrapper.dataset.fieldType;

    if (fieldType === "link" || fieldType === "custom") {
      const anchor = wrapper.querySelector("a");
      if (anchor) {
        if (copyFormat === "markdown_link") {
          const text = anchor.textContent.replace(/\s+/g, " ").trim();
          return `[${text}](${anchor.href})`;
        }
        return anchor.href;
      }
    }

    const content = wrapper.cloneNode(true);
    content
      .querySelectorAll(".cell-copy-btn")
      .forEach((button) => button.remove());

    return content.textContent.replace(/\s+/g, " ").trim();
  }

  async writeToClipboard(text) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch (_error) {
      const textarea = document.createElement("textarea");
      textarea.value = text;
      textarea.setAttribute("readonly", "");
      textarea.style.position = "fixed";
      textarea.style.opacity = "0";
      document.body.appendChild(textarea);
      textarea.select();

      const copied = document.execCommand("copy");
      document.body.removeChild(textarea);
      return copied;
    }
  }
}
