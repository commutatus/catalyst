import LocalTime from "local-time";
import * as bootstrap from "bootstrap";
window.bootstrap = bootstrap;

export function initializeComponents(select2Parent = null) {
  let select2Options = {
    theme: "bootstrap-5",
  };
  if (select2Parent) {
    select2Options.dropdownParent = select2Parent;
  }
  $(".select-2").each(function () {
    select2Options.closeOnSelect = !$(this).prop("multiple");
    $(this).select2(select2Options);
  });
  document.querySelectorAll("[data-behaviour='date-only']").forEach(function(el) {
    flatpickr(el, {
      dateFormat: "d-m-Y",
      allowInput: !el.hasAttribute("readonly"),
      onOpen: function (selectedDates, dateStr, instance) {
        $(instance.altInput).prop('readonly', true);
      },
      onClose: function (selectedDates, dateStr, instance) {
        $(instance.altInput).prop('readonly', false);
        $(instance.altInput).trigger("blur");
      }
    });
  });
  document.querySelectorAll("[data-behaviour='date-time']").forEach(function(el) {
    flatpickr(el, {
      enableTime: true,
      allowInput: !el.hasAttribute("readonly"),
      onOpen: function (selectedDates, dateStr, instance) {
        $(instance.altInput).prop('readonly', true);
      },
      onClose: function (selectedDates, dateStr, instance) {
        $(instance.altInput).prop('readonly', false);
        $(instance.altInput).trigger("blur");
      }
    });
  });
  flatpickr("[data-behaviour='filter'][data-filter-type='date']", {
    mode: "range",
  });
  var el = document.getElementsByClassName("selected-columns-list");
  if (el[0]) {
    Sortable.create(el[0], {
      handle: ".dragger",
      animation: 150,
    });
  }
  $("select").each(function () {
    $(this).select2({
      theme: "bootstrap-5",
      dropdownParent: $(this).parent(),
    });
  });
  var headerElemHeight = $(".page-top-bar").height() + 64;
  var calculatedHeight = "calc(100vh - " + headerElemHeight + "px" + ")";
  $(".table-wrapper").css("maxHeight", calculatedHeight);
  LocalTime.start();
}
