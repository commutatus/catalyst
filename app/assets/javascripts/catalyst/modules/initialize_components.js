import * as bootstrap from "bootstrap";
import LocalTime from "local-time";

window.bootstrap = bootstrap;

export function initializeComboboxes(root = document) {
  root
    .querySelectorAll('[data-bs-toggle="combobox"]')
    .forEach((toggle) => bootstrap.Combobox.getOrCreateInstance(toggle));
}

// Drag-and-drop for the "Manage columns" list. Fixed columns can't move and
// nothing can be dropped above the first one. Safe to call repeatedly.
export function initializeVisibleColumnsSortable() {
  const list = document.querySelector(".visible-columns-list");
  if (!list || typeof Sortable === "undefined" || Sortable.get(list)) return;

  Sortable.create(list, {
    handle: ".dragger",
    animation: 150,
    filter: ".fixed",
    ghostClass: "ghost-class",
    onStart() {
      this.el.classList.add("no-hover");
    },
    onEnd() {
      setTimeout(() => {
        this.el.classList.remove("no-hover");
      }, 100);
    },
    onMove(evt) {
      const { dragged, related, from } = evt;
      if (related?.classList.contains("fixed")) return false;

      const isBeforeFirst = from.children[0] === related;
      if (isBeforeFirst && !dragged.classList.contains("fixed")) return false;
      return true;
    },
  });
}

export function initializeComponents() {
  initializeComboboxes();
  initializeVisibleColumnsSortable();
  LocalTime.start();
}
