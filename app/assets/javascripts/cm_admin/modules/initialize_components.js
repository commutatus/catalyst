import * as bootstrap from "bootstrap";
import LocalTime from "local-time";

window.bootstrap = bootstrap;

export function initializeComponents() {
  const el = document.querySelectorAll(".visible-columns-list");
  if (el[0]) {
    Sortable.create(el[0], {
      handle: ".dragger",
      animation: 150,
    });
  }

  LocalTime.start();
}
