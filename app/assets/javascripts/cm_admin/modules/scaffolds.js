import jQuery from "jquery";
window.jQuery = jQuery;
window.$ = jQuery;

// This is a hack to fix 'process is not defined'
// Ref article: https://adambien.blog/roller/abien/entry/uncaught_referenceerror_process_is_not
// Based on this filter dropdown works.
window.process = {
  env: {
    NODE_ENV: "development"
  }
};

import "moment";
import "bootstrap";
import "@popperjs/core";
import "flatpickr";
import "lexxy";
import "@rails/actiontext";
import LocalTime from "local-time";

import "daterangepicker";

document.addEventListener("turbo:load", function () {
  // scroll to bottom of comments
  const list = $("[data-behaviour='comments-wrapper']");
  if (list.length) {
    setTimeout(() => {
      list.scrollTop(list[0].scrollHeight);
    }, 50);
  }

  document
    .querySelectorAll("[data-behaviour='date-only']")
    .forEach(function (el) {
      flatpickr(el, {
        altInput: true,
        altInputClass: "field-control",
        dateFormat: "d-m-Y",
        altFormat: window.cmAdminConfig.displayDateFormat,
        allowInput: !el.hasAttribute("readonly"),
        onOpen: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", true);
        },
        onClose: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        }
      });
    });
  document
    .querySelectorAll("[data-behaviour='date-time']")
    .forEach(function (el) {
      flatpickr(el, {
        enableTime: true,
        altInput: true,
        altInputClass: "field-control",
        dateFormat: "d-m-Y H:i",
        altFormat: window.cmAdminConfig.displayDateTimeFormat,
        allowInput: !el.hasAttribute("readonly"),
        onOpen: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", true);
        },
        onClose: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        }
      });
    });
  flatpickr("[data-behaviour='filter'][data-filter-type='date']", {
    mode: "range"
  });
  document.querySelectorAll(".tom-select").forEach((selectElement) => {
    window.cmSelect(selectElement);
  });

  LocalTime.start();

  document
    .querySelectorAll(".tom-select-fetch:not([data-controller])")
    .forEach(function (element) {
      if (!element.tomselect) {
        // If Stimulus controller is not attached, initialize with basic fetch config
        window.cmSelect(element, { url: element.dataset.fetchUrl });
      }
    });

  const bsToast = $('[data-behaviour="toast"]')[0];
  if (bsToast) {
    const toast = new bootstrap.Toast(bsToast);
    toast.show();
  }
  var el = $("[data-section='nested-form-body']");
  if (el[0]) {
    for (var i = 0; i < el.length; i++) {
      Sortable.create(el[i], {
        group: "nested",
        handle: ".drag-handle",
        animation: 150,
        fallbackOnBody: true,
        swapThreshold: 0.65,
        onStart: function (evt) {
          $(evt.item).find('.tom-select').each(function () {
            if (this.tomselect) {
              $(this).attr('data-original-value', this.tomselect.getValue());
              this.tomselect.destroy();
            }
          });
        },
        onEnd: function (evt) {
          $(evt.item).find('.tom-select').each(function () {
            if (window.cmSelect && !this.tomselect) {
              const originalValue = $(this).attr('data-original-value');
              if (originalValue) {
                $(this).val(originalValue);
                $(this).removeAttr('data-original-value');
              }

              window.cmSelect(this);

              if (originalValue && this.tomselect) {
                this.tomselect.setValue(originalValue);
              }
            }
          });
        },
        onUpdate: function (evt) {
          var itemEl = evt.item;
          var container = $(itemEl).parent('[data-section="nested-form-body"]');

          container.find("[data-section='draggable']").each(function (index, el) {
            $(el).find(".hidden-position").val(index + 1);
          });

          $('[data-cm-id="cm_serial_no"]').each((index, field) => {
            $(field).val(index + 1);
          });

          container.find('.tom-select').each(function () {
            const originalValue = $(this).attr('data-original-value');
            if (originalValue) {
              $(this).val(originalValue);
              $(this).removeAttr('data-original-value');

              if (this.tomselect) {
                this.tomselect.destroy();
              }
              if (window.cmSelect) {
                window.cmSelect(this);
                if (this.tomselect) {
                  this.tomselect.setValue(originalValue);
                }
              }
            }
          });
        }
      });
    }
  }
  var el = document.getElementsByClassName("visible-columns-list");
  if (el[0]) {
    Sortable.create(el[0], {
      handle: ".dragger",
      animation: 150,
      filter: ".fixed",
      onStart: function () {
        this.el.classList.add("no-hover");
      },
      onEnd: function () {
        setTimeout(() => {
          this.el.classList.remove("no-hover");
        }, 100);
      },
      ghostClass: "ghost-class",
      onMove: function (evt) {
        // Prevent placing anything above the fixed item
        const dragged = evt.dragged;
        const related = evt.related;
        const list = evt.from;

        // If the target position is before the first element
        const isTryingToPlaceBeforeFirst = list.children[0] === related;
        const isDraggedNotFixed = !dragged.classList.contains("fixed");

        if (isTryingToPlaceBeforeFirst && isDraggedNotFixed) {
          return false; // Cancel move
        }
      }
    });
  }
});

$(document).on(
  "click",
  '[data-behaviour="toggle-profile-popup"]',
  function (e) {
    e.stopPropagation();
    $('[data-behaviour="profile-popup"]').toggleClass("hidden");
  }
);

$(document).on("click", function (e) {
  var popup = $('[data-behaviour="profile-popup"]');
  if (!popup.is(e.target) && popup.has(e.target).length === 0) {
    popup.addClass("hidden");
  }
});

$(document).on(
  "click",
  '[data-behaviour="permission-check-box"]',
  function (e) {
    var form_check = $(this).closest(".permission-check");
    var form_field = $(this).closest(".form-field");
    if ($(this).is(":checked")) {
      form_check.find(".cm-select-tag").removeClass("hidden");
    } else {
      form_check.find(".cm-select-tag").addClass("hidden");
    }
    if (
      form_field.find('[data-behaviour="permission-check-box"]:checked')
        .length ==
      form_field.find('[data-behaviour="permission-check-box"]').length
    ) {
      form_field
        .find('[data-behaviour="permission-check-all"]')
        .prop("checked", true);
    } else {
      form_field
        .find('[data-behaviour="permission-check-all"]')
        .prop("checked", false);
    }
  }
);

$(document).on(
  "click",
  '[data-behaviour="permission-check-all"]',
  function (e) {
    var form_field = $(this).closest(".form-field");
    if ($(this).is(":checked")) {
      form_field
        .find('[data-behaviour="permission-check-box"]')
        .prop("checked", true);
      form_field.find(".cm-select-tag").removeClass("hidden");
    } else {
      form_field
        .find('[data-behaviour="permission-check-box"]')
        .prop("checked", false);
      form_field.find(".cm-select-tag").addClass("hidden");
    }
  }
);

$(document).on("change", '[data-behaviour="permission-toggle"]', function (e) {
  const isOn = this.checked;
  const targetName = this.id.replace("toggle-", "");
  const formInner = $(`[data-target="${targetName}"]`);

  if (formInner) {
    if (!isOn) {
      formInner
        .find('[data-behaviour="permission-check-all"]')
        .prop("checked", false);
      formInner
        .find('[data-behaviour="permission-check-box"]')
        .prop("checked", false);
      formInner.find(".cm-select-tag").addClass("hidden");
    }

    formInner.toggleClass("hidden");
  }
});

$(document).on("input", '[data-behaviour="permission-search"]', function () {
  const searchText = this.value.toLowerCase();
  const wrapper = $('[data-section="permission-models-wrapper"]');
  const items = wrapper.find('[data-section="permission-model-item"]');

  items.each(function () {
    const nameDiv = $(this).find('[data-section="permission-model-name"]');
    const nameText = nameDiv.text().toLowerCase();

    if (nameText.includes(searchText) || searchText === "") {
      $(this).show();
    } else {
      $(this).hide();
    }
  });
});

window.addEventListener("popstate", (e) => window.location.reload());

// sidebar_toggle
document.addEventListener("turbo:load", function () {
  var $sidebar = $('[data-section="sidebar"]');
  var $toggleButton = $('[data-action="toggle-sidebar"]');

  $toggleButton.on("click", function () {
    var leftPosition = $sidebar.hasClass("open") ? "-212px" : "0";

    $sidebar.animate({ left: leftPosition }, 300, function () {
      $sidebar.toggleClass("open");

      if ($sidebar.hasClass("open")) {
        $toggleButton.find(".fa-bars").addClass("hidden");
        $toggleButton.find(".fa-times").removeClass("hidden");
      } else {
        $toggleButton.find(".fa-bars").removeClass("hidden");
        $toggleButton.find(".fa-times").addClass("hidden");
      }
    });
  });
});

document.addEventListener("turbo:load", () => {
  const scopedDropdowns = document.querySelectorAll(
    ".cm-filters-v2 [data-bs-toggle='dropdown']"
  );

  scopedDropdowns.forEach((dropdownTriggerEl) => {
    new bootstrap.Dropdown(dropdownTriggerEl, {
      popperConfig: (defaultConfig) => ({
        ...defaultConfig,
        strategy: "fixed"
      })
    });
  });
});

document.addEventListener("turbo:load", () => {
  $(document).on(
    "click",
    "[data-behaviour='kanban-view'], [data-behaviour='card-view']",
    function () {
      const url = new URL(window.location.href);
      const view_type = $(this).data("behaviour").split("-")[0];
      url.searchParams.delete("view_type");
      if (view_type === "kanban") url.searchParams.delete("page");
      url.searchParams.set("view_type", view_type);
      window.location.replace(url.toString());
    }
  );

  $(document).on("click", "[data-behaviour='table-view']", function () {
    const url = new URL(window.location.href);
    url.searchParams.delete("view_type");
    window.location.replace(url.toString());
  });
});

// Scroll active tab into view on mobile when page loads
document.addEventListener("turbo:load", function () {
  const tabsContainer = document.querySelector(".tabs");
  const activeTab = tabsContainer?.querySelector(".nav-link.active");

  if (tabsContainer && activeTab) {
    activeTab.scrollIntoView({
      behavior: "instant",
      inline: "center",
      block: "nearest"
    });
  }
});

document.addEventListener("turbo:load", function () {
  const bs = window.bootstrap;
  if (!bs?.Tooltip) return;

  document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach((el) => {
    new bs.Tooltip(el);
  });

  document.querySelectorAll('[data-overflow-tooltip="true"]').forEach((el) => {
    el.addEventListener("mouseenter", function () {
      const isOverflowing = el.scrollWidth > el.clientWidth;
      if (!isOverflowing) {
        const existing = bs.Tooltip.getInstance(el);
        if (existing) existing.dispose();
        return;
      }

      const instance = bs.Tooltip.getOrCreateInstance(el, {
        trigger: "manual",
        placement: el.getAttribute("data-bs-placement") || "top",
      });
      instance.show();
    });

    el.addEventListener("mouseleave", function () {
      const instance = bs.Tooltip.getInstance(el);
      if (instance) instance.hide();
    });
  });
});

document.addEventListener("turbo:before-cache", function () {
  const bs = window.bootstrap;
  if (!bs?.Tooltip) return;

  const disposeTooltip = (el) => {
    const instance = bs.Tooltip.getInstance(el);
    if (instance) instance.dispose();
  };

  document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach(disposeTooltip);

  document.querySelectorAll('[data-overflow-tooltip="true"]').forEach(disposeTooltip);
});