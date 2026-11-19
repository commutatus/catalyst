import jQuery from "jquery";
import { markViewChanged } from "cm_admin/utils/view_state";
window.jQuery = jQuery;
window.$ = jQuery;

import "moment";
import "bootstrap";
import "flatpickr";
import { yearSelectOptions } from "cm_admin/utils/flatpickr_year_select";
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

  // scroll to top if there are form validation errors
  const formErrors = $(".flag-alert, .alert.theme-danger");
  if (formErrors.length) {
    formErrors[0].scrollIntoView({ behavior: "smooth", block: "start" });
  }

  document
    .querySelectorAll(
      "[data-behaviour='date-only']:not([data-flatpickr-managed])",
    )
    .forEach(function (el) {
      flatpickr(el, {
        ...yearSelectOptions(el),
        altInput: true,
        altInputClass: "field-control",
        dateFormat: "d-m-Y",
        altFormat: window.cmAdminConfig.displayDateFormat,
        allowInput: !el.hasAttribute("readonly"),
        onClose: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        },
      });
    });
  document
    .querySelectorAll(
      "[data-behaviour='date-time']:not([data-flatpickr-managed])",
    )
    .forEach(function (el) {
      flatpickr(el, {
        ...yearSelectOptions(el),
        enableTime: true,
        altInput: true,
        altInputClass: "field-control",
        dateFormat: "d-m-Y H:i",
        altFormat: window.cmAdminConfig.displayDateTimeFormat,
        allowInput: !el.hasAttribute("readonly"),
        onClose: function (selectedDates, dateStr, instance) {
          $(instance.altInput).prop("readonly", false);
          $(instance.altInput).trigger("blur");
        },
      });
    });
  document
    .querySelectorAll("[data-filter-target='filter'][data-filter-type='date']")
    .forEach(function (el) {
      flatpickr(el, {
        mode: "range",
        ...yearSelectOptions(el),
      });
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

  initializeNestedFormSortable();
});

function initializeNestedFormSortable() {
  var el = $('[data-section="nested-form-body"]');

  el.each(function (index) {
    var $container = $(this);

    // Always destroy existing sortable instance if it exists
    if (this.sortable) {
      this.sortable.destroy();
    }

    var draggableItems = $container.find('[data-section="draggable"]');

    if (draggableItems.length > 0) {
      // Generate a unique group name for this container to prevent dragging between different containers
      let uniqueGroup = "nested-" + index;
      const uniqueClass = $container
        .attr("class")
        .match(/insert-cm-nested-position-\d+/);
      if (uniqueClass) {
        uniqueGroup = uniqueClass[0];
      } else {
        // Fallback: use a data attribute or generate a stable ID based on the container's position
        if (!$container.attr("data-sortable-group")) {
          $container.attr("data-sortable-group", "nested-group-" + index);
        }
        uniqueGroup = $container.attr("data-sortable-group");
      }

      Sortable.create(this, {
        group: uniqueGroup,
        handle: ".drag-handle",
        animation: 150,
        ghostClass: "ghost-class",
        dragClass: "sortable-drag",
        chosenClass: "sortable-chosen",
        forceFallback: true,
        fallbackClass: "sortable-fallback",
        fallbackOnBody: false,
        fallbackTolerance: 0,
        delay: 0,
        touchStartThreshold: 0,
        setData: function (dataTransfer, dragEl) {
          dataTransfer.effectAllowed = "move";
        },
        onStart: function (evt) {
          evt.from.classList.add("sortable--dragging");
          $(evt.item)
            .find(".tom-select")
            .each(function () {
              if (this.tomselect) {
                $(this).attr("data-original-value", this.tomselect.getValue());
                this.tomselect.destroy();
              }
            });
        },
        onEnd: function (evt) {
          evt.from.classList.remove("sortable--dragging");
          evt.to.classList.remove("sortable--dragging");
          $(evt.item)
            .find(".tom-select")
            .each(function () {
              if (window.cmSelect && !this.tomselect) {
                const originalValue = $(this).attr("data-original-value");
                if (originalValue) {
                  $(this).val(originalValue);
                  $(this).removeAttr("data-original-value");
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

          updateAllPositions(container);

          $('[data-cm-id="cm_serial_no"]').each((index, field) => {
            $(field).val(index + 1);
          });

          container.find(".tom-select").each(function () {
            const originalValue = $(this).attr("data-original-value");
            if (originalValue) {
              $(this).val(originalValue);
              $(this).removeAttr("data-original-value");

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
        },
      });
    }
  });

  // Handle visible columns list (master section drag-drop)
  var visibleCols = document.getElementsByClassName("visible-columns-list");
  if (visibleCols[0]) {
    Sortable.create(visibleCols[0], {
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
        const dragged = evt.dragged;
        const related = evt.related;
        const list = evt.from;

        if (related && related.classList.contains("fixed")) {
          return false;
        }

        const isTryingToPlaceBeforeFirst = list.children[0] === related;
        const isDraggedNotFixed = !dragged.classList.contains("fixed");

        if (isTryingToPlaceBeforeFirst && isDraggedNotFixed) {
          return false;
        }
      },
    });
  }
}

// Handle position assignment for newly added nested form fields
$(document).on("click", '[data-action*="cm-nested-forms#add"]', function () {
  var button = $(this);
  var container = button
    .closest(".nested-field-wrapper")
    .find('[data-section="nested-form-body"]');

  updateAllPositions(container);
});

// Reinitialize sortable after save_and_continue or any AJAX form submission
$(document).on("ajax:success", "form", function (event) {
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 300);
});

$(document).on("ajax:complete", "form", function (event) {
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 400);
});

// Native event listeners for Turbo
document.addEventListener("turbo:render", function () {
  // Multiple staggered attempts to ensure initialization
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 50);
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 150);
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 300);
});

document.addEventListener("turbo:load", function () {
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 100);
});

// Also handle pageshow event for back/forward navigation and regular page loads
window.addEventListener("pageshow", function (event) {
  setTimeout(function () {
    initializeNestedFormSortable();
  }, 50);
});

document.addEventListener("turbo:before-render", function () {
  $('[data-section="nested-form-body"]').each(function () {
    if (this.sortable) {
      this.sortable.destroy();
    }
  });
});

// Function to update all positions in a container
function updateAllPositions(container) {
  container.find("[data-section='draggable']").each(function (index, el) {
    $(el)
      .find(".hidden-position")
      .val(index + 1);
  });
}

// Also handle when forms are submitted to ensure positions are correct
$(document).on("submit", "form", function () {
  $('[data-section="nested-form-body"]').each(function () {
    updateAllPositions($(this));
  });
});

// Use MutationObserver as backup for any DOM changes
if (typeof MutationObserver !== "undefined") {
  var observer = new MutationObserver(function (mutations) {
    var needsReinit = false;
    mutations.forEach(function (mutation) {
      if (mutation.type === "childList") {
        mutation.addedNodes.forEach(function (node) {
          if (node.nodeType === 1) {
            // Check if added node is or contains nested form body
            if (
              $(node).is('[data-section="nested-form-body"]') ||
              $(node).find('[data-section="nested-form-body"]').length > 0 ||
              $(node).hasClass("nested-fields")
            ) {
              needsReinit = true;
              var container = $(node).closest(
                '[data-section="nested-form-body"]',
              );
              if (container.length > 0) {
                setTimeout(function () {
                  updateAllPositions(container);
                }, 150);
              }
            }
          }
        });
      }
    });

    if (needsReinit) {
      setTimeout(function () {
        initializeNestedFormSortable();
      }, 200);
    }
  });

  // Observe the entire document body for changes
  observer.observe(document.body, { childList: true, subtree: true });
}

// Aggressive fallback: periodic check to ensure sortable is initialized
(function checkSortable() {
  var el = $('[data-section="nested-form-body"]');
  var needsInit = false;

  el.each(function () {
    // Check if this element has draggable children but no sortable instance
    var $this = $(this);
    var hasDraggable = $this.find('[data-section="draggable"]').length > 0;
    var hasSortable = !!this.sortable;

    if (hasDraggable && !hasSortable) {
      needsInit = true;
    }
  });

  if (needsInit) {
    initializeNestedFormSortable();
  }

  // Check every 2 seconds
  setTimeout(checkSortable, 2000);
})();

$(document).on(
  "click",
  '[data-behaviour="toggle-profile-popup"]',
  function (e) {
    e.stopPropagation();
    $('[data-behaviour="profile-popup"]').toggleClass("hidden");
  },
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
  },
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
  },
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

document.addEventListener("turbo:load", () => {
  const scopedDropdowns = document.querySelectorAll(
    ".cm-filters-v2 [data-bs-toggle='menu']",
  );

  scopedDropdowns.forEach((dropdownTriggerEl) => {
    new bootstrap.Menu(dropdownTriggerEl, { strategy: "fixed" });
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
      markViewChanged();
      window.location.replace(url.toString());
    },
  );

  $(document).on("click", "[data-behaviour='table-view']", function () {
    const url = new URL(window.location.href);
    url.searchParams.delete("view_type");
    markViewChanged();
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
      block: "nearest",
    });
  }
});

document.addEventListener("turbo:load", function () {
  const bs = window.bootstrap;
  if (!bs?.Tooltip) return;

  document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach((el) => {
    bs.Tooltip.getOrCreateInstance(
      el,
      el.dataset.bsOffset ? {} : { offset: [0, 6] },
    );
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
        ...(el.dataset.bsOffset ? {} : { offset: [0, 6] }),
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

  document
    .querySelectorAll('[data-bs-toggle="tooltip"]')
    .forEach(disposeTooltip);

  document
    .querySelectorAll('[data-overflow-tooltip="true"]')
    .forEach(disposeTooltip);
});

// Until the editor module evaluates, an <lexxy-editor> is not form-associated,
// so a submit that beats it would silently drop the field. Defer it until the
// editor is defined, then re-dispatch the submit.
document.addEventListener(
  "submit",
  (event) => {
    const form = event.target;
    if (!(form instanceof HTMLFormElement)) return;
    if (!form.querySelector("lexxy-editor")) return;
    if (customElements.get("lexxy-editor")) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (form.dataset.lexxySubmitDeferred) return;
    form.dataset.lexxySubmitDeferred = "true";
    customElements.whenDefined("lexxy-editor").then(() => {
      delete form.dataset.lexxySubmitDeferred;
      if (event.submitter) form.requestSubmit(event.submitter);
      else form.requestSubmit();
    });
  },
  true,
);
