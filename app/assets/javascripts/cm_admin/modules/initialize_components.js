import LocalTime from "local-time";
import intlTelInput from "intl-tel-input";
import * as bootstrap from "bootstrap";
window.bootstrap = bootstrap;

export function initializeComponents(reinitializeSelect = true) {
  document.querySelectorAll(".tom-select").forEach((selectElement) => {
    window.cmSelect(selectElement, { reinitializeSelect });
  });

  var el = document.getElementsByClassName("visible-columns-list");
  if (el[0]) {
    Sortable.create(el[0], {
      handle: ".dragger",
      animation: 150,
    });
  }

  LocalTime.start();
}
