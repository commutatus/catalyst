import { Controller } from "@hotwired/stimulus";

// "/" at the start of an empty message lists the skills; the text after "/" filters them.
const COMMAND = /^\/([a-z_]*)$/;

export default class extends Controller {
  static targets = ["menu", "item", "input"];

  filter() {
    if (!this.hasMenuTarget) return;

    const match = this.text.match(COMMAND);
    const matching = match
      ? this.itemTargets.filter((item) =>
          item.dataset.name.startsWith(match[1]),
        )
      : [];
    this.itemTargets.forEach((item) => {
      item.hidden = !matching.includes(item);
    });
    this.menuTarget.hidden = matching.length === 0;
    this.select(matching[0]);
  }

  navigate(event) {
    if (!this.isOpen) return;

    const items = this.itemTargets.filter((item) => !item.hidden);
    const index = items.indexOf(this.selected);
    switch (event.key) {
      case "ArrowDown":
        this.select(items[(index + 1) % items.length]);
        break;
      case "ArrowUp":
        this.select(items[(index - 1 + items.length) % items.length]);
        break;
      case "Enter":
      case "Tab":
        this.insert(this.selected);
        break;
      case "Escape":
        this.menuTarget.hidden = true;
        break;
      default:
        return;
    }
    event.preventDefault();
    event.stopImmediatePropagation();
  }

  choose(event) {
    this.insert(event.currentTarget);
  }

  insert(item) {
    if (!item) return;

    this.inputTarget.value = `<p>/${item.dataset.name}&nbsp;</p>`;
    this.menuTarget.hidden = true;
    this.inputTarget.focus();
  }

  select(item) {
    this.itemTargets.forEach((each) =>
      each.setAttribute("aria-selected", String(each === item)),
    );
  }

  get selected() {
    return this.itemTargets.find(
      (item) => item.getAttribute("aria-selected") === "true",
    );
  }

  get isOpen() {
    return this.hasMenuTarget && !this.menuTarget.hidden;
  }

  get text() {
    const html = this.inputTarget.value || "";
    return new DOMParser().parseFromString(html, "text/html").body.textContent;
  }
}
