import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["text", "toggle", "ellipsis", "label"];

  connect() {
    this.collapsed = true;
    this.ro = new ResizeObserver(() => {
      if (this.collapsed) this.sync();
    });
    this.ro.observe(this.textTarget);
    this.beforeCache = () => {
      this.restoreText();
      this.textTarget.style.paddingRight = "";
      this.clearTogglePosition();
    };
    document.addEventListener("turbo:before-cache", this.beforeCache);
    this.sync();
    document.fonts?.ready?.then(() => this.sync());
  }

  disconnect() {
    document.removeEventListener("turbo:before-cache", this.beforeCache);
    this.ro?.disconnect();
  }

  toggle(event) {
    event.preventDefault();
    this.collapsed = !this.collapsed;
    this.sync();
  }

  sync() {
    this.ensureOriginalTexts();
    this.textTarget.classList.toggle("is-clamped", this.collapsed);
    this.restoreText();
    const overflowing = this.collapsed && this.isOverflowing();
    this.element.classList.toggle("is-expanded", !this.collapsed);
    this.toggleTarget.classList.toggle("d-none", this.collapsed && !overflowing);
    this.ellipsisTarget.classList.toggle("d-none", !this.collapsed);
    this.labelTarget.textContent = this.collapsed ? "View more" : "View less";
    if (overflowing) {
      this.reserveToggleSpace();
      this.shortenForToggle();
      this.positionToggle();
    } else {
      this.textTarget.style.paddingRight = "";
      this.clearTogglePosition();
    }
  }

  ensureOriginalTexts() {
    const stale = !this.originalTexts || [...this.originalTexts.keys()].some((node) => !node.isConnected);
    if (!stale) return;

    this.originalTexts = new Map(this.textNodes().map((node) => [node, node.textContent]));
    this.hiddenParents = [];
  }

  isOverflowing() {
    return this.textTarget.scrollHeight > this.textTarget.clientHeight + 1;
  }

  reserveToggleSpace() {
    this.textTarget.style.paddingRight = `${this.toggleTarget.offsetWidth + 8}px`;
  }

  shortenForToggle() {
    let removed = 0;
    while (this.textTarget.scrollHeight > this.textTarget.clientHeight + 1 && removed < 150) {
      if (!this.chompLastChars()) break;
      removed += 1;
    }
  }

  chompLastChars() {
    const nodes = this.textNodes();
    for (let i = nodes.length - 1; i >= 0; i--) {
      const node = nodes[i];
      const text = node.textContent;
      if (!text.trim()) continue;

      node.textContent = text.slice(0, Math.max(text.length - 4, 0));
      this.hideBlankAncestors(node);
      return true;
    }
    return false;
  }

  hideBlankAncestors(node) {
    let parent = node.parentElement;
    while (parent && parent !== this.textTarget) {
      if (parent.textContent.trim() !== "") break;
      parent.style.display = "none";
      if (!this.hiddenParents.includes(parent)) this.hiddenParents.push(parent);
      parent = parent.parentElement;
    }
  }

  restoreText() {
    if (!this.originalTexts) return;

    this.originalTexts.forEach((text, node) => {
      node.textContent = text;
    });
    this.hiddenParents.forEach((el) => {
      el.style.display = "";
    });
    this.hiddenParents = [];
  }

  positionToggle() {
    const lastRect = this.lastVisibleLineRect();
    if (!lastRect) return;

    const hostRect = this.element.getBoundingClientRect();
    const toggle = this.toggleTarget;
    const lineHeight = parseFloat(getComputedStyle(this.textTarget).lineHeight) || lastRect.height;
    const halfLeading = Math.max((lineHeight - lastRect.height) / 2, 0);
    toggle.style.right = "auto";
    toggle.style.left = `${Math.min(lastRect.right - hostRect.left + 2, hostRect.width - toggle.offsetWidth - 4)}px`;
    toggle.style.top = `${lastRect.top - halfLeading - hostRect.top}px`;
  }

  clearTogglePosition() {
    this.toggleTarget.style.right = "";
    this.toggleTarget.style.left = "";
    this.toggleTarget.style.top = "";
  }

  lastVisibleLineRect() {
    const boxBottom = this.textTarget.getBoundingClientRect().bottom;
    let lastRect = null;

    const walker = document.createTreeWalker(this.textTarget, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const range = document.createRange();
      range.selectNodeContents(walker.currentNode);
      for (const rect of range.getClientRects()) {
        if (rect.width > 0 && rect.height > 0 && rect.bottom <= boxBottom + 1) {
          if (!lastRect || rect.bottom > lastRect.bottom + 1 ||
              (Math.abs(rect.bottom - lastRect.bottom) <= 1 && rect.right > lastRect.right)) {
            lastRect = rect;
          }
        }
      }
    }
    return lastRect;
  }

  textNodes() {
    const nodes = [];
    const walker = document.createTreeWalker(this.textTarget, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) nodes.push(walker.currentNode);
    return nodes;
  }
}
