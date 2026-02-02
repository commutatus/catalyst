import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    this.scrollRaf = null;
    this.updateScrolledClass();
  }

  disconnect() {
    if (this.scrollRaf) {
      cancelAnimationFrame(this.scrollRaf);
      this.scrollRaf = null;
    }
  }

  onScroll() {
    if (this.scrollRaf) return;

    this.scrollRaf = requestAnimationFrame(() => {
      this.updateScrolledClass();
      this.scrollRaf = null;
    });
  }

  updateScrolledClass() {
    const isScrolledX = this.element.scrollLeft > 0;
    this.element.classList.toggle("is-scrolled-x", isScrolledX);
  }
}
