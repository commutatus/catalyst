import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cards"];

  connect() {
    this.lastScrollTop = 0;
    this.bindScrollEvent();
    this.cardsTargets.forEach((element) => {
      if (element.dataset.page === "0") {
        this.loadMoreRecords(element);
      }
    });
  }

  bindScrollEvent() {
    if (!this.cardsTargets) return;

    this.cardsTargets.forEach((element) => {
      element.removeEventListener("scroll", this.handleScroll);
    });

    this.handleScroll = this.handleScroll.bind(this);
    this.cardsTargets.forEach((element) => {
      element.addEventListener("scroll", this.handleScroll);
    });
  }

  handleScroll(event) {
    const element = event.target;

    const scrollTop = element.scrollTop;
    const containerHeight = element.clientHeight;
    const scrollHeight = element.scrollHeight;

    const isScrollingDown = scrollTop > this.lastScrollTop;
    if (!isScrollingDown) {
      this.lastScrollTop = scrollTop;
      return;
    }

    if (scrollTop + containerHeight >= scrollHeight - 1) {
      this.loadMoreRecords(element);
    }

    this.lastScrollTop = scrollTop;
  }

  loadMoreRecords(element) {
    if (element.dataset.loading === "true") return;

    const queryString = window.location.search;
    const currentPage = element.dataset.page || "1";
    const nextPage = parseInt(currentPage, 10) + 1;

    const kanbanContainer = element.closest(".kanban-container");
    if (!kanbanContainer) return;

    const modelUrl = kanbanContainer.dataset.modelUrl;
    if (!modelUrl) return;

    const params = new URLSearchParams(queryString);
    params.set("page", nextPage);
    params.set("kanban_column", element.dataset.columnName);
    params.delete("view_type");
    element.dataset.loading = "true";
    fetch(`${modelUrl}&${params.toString()}`, {
      method: "GET",
      headers: {
        Accept: "text/vnd.turbo-stream.html",
      },
    })
      .then((response) => response.text())
      .then((html) => {
        Turbo.renderStreamMessage(html);
        element.dataset.page = nextPage;
      })
      .catch((error) => {
        console.error("Error loading more kanban records:", error);
      })
      .finally(() => {
        element.dataset.loading = "false";
      });
  }

  disconnect() {
    if (this.cardsTargets) {
      this.cardsTargets.forEach((element) => {
        element.removeEventListener("scroll", this.handleScroll);
      });
    }
  }
}
