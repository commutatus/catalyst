import * as bootstrap from "bootstrap";
import "intl-tel-input";
import LocalTime from "local-time";

import { yearSelectOptions } from "cm_admin/utils/flatpickr_year_select";
window.bootstrap = bootstrap;

export function initializeComponents(reinitializeSelect = true) {
  document.querySelectorAll(".tom-select").forEach((selectElement) => {
    window.cmSelect(selectElement, { reinitializeSelect });
  });

  document
    .querySelectorAll(
      "[data-behaviour='date-only']:not([data-flatpickr-managed])",
    )
    .forEach((el) => {
      flatpickr(el, {
        ...yearSelectOptions(el),
        dateFormat: "d-m-Y",
        allowInput: !el.hasAttribute("readonly"),
        onOpen(selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", true);
        },
        onClose(selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        },
      });
    });
  document
    .querySelectorAll(
      "[data-behaviour='date-time']:not([data-flatpickr-managed])",
    )
    .forEach((el) => {
      flatpickr(el, {
        ...yearSelectOptions(el),
        enableTime: true,
        allowInput: !el.hasAttribute("readonly"),
        onOpen(selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", true);
        },
        onClose(selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        },
      });
    });
  document
    .querySelectorAll("[data-filter-target='filter'][data-filter-type='date']")
    .forEach((el) => {
      flatpickr(el, {
        mode: "range",
        ...yearSelectOptions(el),
      });
    });
  const el = document.querySelectorAll(".visible-columns-list");
  if (el[0]) {
    Sortable.create(el[0], {
      handle: ".dragger",
      animation: 150,
    });
  }

  LocalTime.start();
}
