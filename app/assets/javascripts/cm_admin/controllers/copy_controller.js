import { Controller } from "@hotwired/stimulus";
import { gfm } from "@joplin/turndown-plugin-gfm";
import TurndownService from "turndown";

const turndown = new TurndownService({
  headingStyle: "atx",
  hr: "---",
  codeBlockStyle: "fenced",
  bulletListMarker: "-",
  emDelimiter: "_",
}).use(gfm);

export default class extends Controller {
  static targets = ["source"];
  static toastMessage = "Copied to clipboard";

  async copy(event) {
    event.preventDefault();
    event.stopPropagation();

    const { text, html } = this.copyableText();
    if (!text) return;

    const copied = await this.writeToClipboard(text, html);
    if (!copied) return;

    if (typeof window.toastMessage === "function") {
      window.toastMessage(this.constructor.toastMessage, "success");
    }
  }

  copyableText() {
    if (this.hasSourceTarget) {
      return {
        text: turndown.turndown(this.sourceTarget.innerHTML),
        html: this.sourceTarget.innerHTML.trim(),
      };
    }

    const wrapper = this.element.closest(".cell-content-wrapper");
    if (!wrapper) return { text: "", html: "" };

    const fieldType = wrapper.dataset.fieldType;

    if (fieldType === "link" || fieldType === "custom") {
      const anchor = wrapper.querySelector("a");
      if (anchor) {
        const linkText = anchor.textContent.replace(/\s+/g, " ").trim();
        const linkHref = anchor.href;
        return {
          text: linkText,
          html: `<a href="${linkHref}">${linkText}</a>`,
        };
      }
    }

    const content = wrapper.cloneNode(true);
    content
      .querySelectorAll(".cell-copy-btn")
      .forEach((button) => button.remove());

    const text = content.textContent.replace(/\s+/g, " ").trim();

    const link = content.querySelector("a");
    let html = text;

    if (link) {
      const linkText = link.textContent.trim();
      const linkHref = link.getAttribute("href");
      if (linkText && linkHref) {
        const absoluteHref = new URL(linkHref, window.location.origin).href;
        html = `<a href="${absoluteHref}">${linkText}</a>`;
      }
    }

    return { text, html };
  }

  async writeToClipboard(text, html) {
    try {
      const clipboardItemData = {
        "text/plain": new Blob([text], { type: "text/plain" }),
      };

      if (html && html !== text) {
        clipboardItemData["text/html"] = new Blob([html], {
          type: "text/html",
        });
      }

      const clipboardItem = new ClipboardItem(clipboardItemData);
      await navigator.clipboard.write([clipboardItem]);
      return true;
    } catch (_error) {
      try {
        await navigator.clipboard.writeText(text);
        return true;
      } catch (_fallbackError) {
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
}
