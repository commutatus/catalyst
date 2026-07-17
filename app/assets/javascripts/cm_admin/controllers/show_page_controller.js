import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    this.scrollRaf = null;
    this.scrollTarget = this.element.querySelector(".show-page__inner");
    this.updateScrolledClass();
    if (this.scrollTarget) {
      this.boundOnScroll = this.onScroll.bind(this);
      this.scrollTarget.addEventListener("scroll", this.boundOnScroll);
    }
  }

  disconnect() {
    if (this.scrollTarget && this.boundOnScroll) {
      this.scrollTarget.removeEventListener("scroll", this.boundOnScroll);
    }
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
    const isScrolled = this.scrollTarget
      ? this.scrollTarget.scrollTop > 0
      : false;
    this.element.classList.toggle("is-scrolled", isScrolled);
  }
}
