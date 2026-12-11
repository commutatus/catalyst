import "@rails/actiontext";
import "bootstrap";
import jQuery from "jquery";
import "lexxy";
import LocalTime from "local-time";

import {
  initializeComboboxes,
  initializeVisibleColumnsSortable,
} from "catalyst/modules/initialize_components";
import { markViewChanged } from "catalyst/utils/view_state";

window.jQuery = jQuery;
window.$ = jQuery;

document.addEventListener("turbo:load", () => {
  initializeComboboxes();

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

  LocalTime.start();

  const bsToast = $('[data-behaviour="toast"]')[0];
  if (bsToast) {
    const toast = new bootstrap.Toast(bsToast);
    toast.show();
  }

  initializeVisibleColumnsSortable();
});

$(document).on("click", '[data-behaviour="toggle-profile-popup"]', (e) => {
  e.stopPropagation();
  $('[data-behaviour="profile-popup"]').toggleClass("hidden");
});

$(document).on("click", (e) => {
  const popup = $('[data-behaviour="profile-popup"]');
  if (!popup.is(e.target) && popup.has(e.target).length === 0) {
    popup.addClass("hidden");
  }
});

$(document).on(
  "click",
  '[data-behaviour="permission-check-box"]',
  function (_e) {
    const form_check = $(this).closest(".permission-check");
    const form_field = $(this).closest(".form-field");
    if ($(this).is(":checked")) {
      form_check.find(".ct-select-tag").removeClass("hidden");
    } else {
      form_check.find(".ct-select-tag").addClass("hidden");
    }
    if (
      form_field.find('[data-behaviour="permission-check-box"]:checked')
        .length ===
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
  function (_e) {
    const form_field = $(this).closest(".form-field");
    if ($(this).is(":checked")) {
      form_field
        .find('[data-behaviour="permission-check-box"]')
        .prop("checked", true);
      form_field.find(".ct-select-tag").removeClass("hidden");
    } else {
      form_field
        .find('[data-behaviour="permission-check-box"]')
        .prop("checked", false);
      form_field.find(".ct-select-tag").addClass("hidden");
    }
  },
);

$(document).on("change", '[data-behaviour="permission-toggle"]', function (_e) {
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
      formInner.find(".ct-select-tag").addClass("hidden");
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

window.addEventListener("popstate", (_e) => window.location.reload());

document.addEventListener("turbo:load", () => {
  const scopedDropdowns = document.querySelectorAll(
    ".ct-filters-v2 [data-bs-toggle='menu']",
  );

  scopedDropdowns.forEach((dropdownTriggerEl) => {
    new bootstrap.Menu(dropdownTriggerEl, { strategy: "fixed" });
  });
});

document.addEventListener("turbo:load", () => {
  $(document).on(
    "click",
    "[data-behaviour='kanban-view'], [data-behaviour='card-view'], [data-behaviour='calendar-view']",
    function () {
      const url = new URL(window.location.href);
      const view_type = $(this).data("behaviour").split("-")[0];
      url.searchParams.delete("view_type");
      if (view_type === "kanban" || view_type === "calendar")
        url.searchParams.delete("page");
      url.searchParams.delete("calendar_day");
      url.searchParams.set("view_type", view_type);
      markViewChanged();
      window.location.replace(url.toString());
    },
  );

  $(document).on("click", "[data-behaviour='table-view']", () => {
    const url = new URL(window.location.href);
    url.searchParams.delete("view_type");
    url.searchParams.delete("calendar_day");
    markViewChanged();
    window.location.replace(url.toString());
  });
});

document.addEventListener("turbo:load", () => {
  const bs = window.bootstrap;
  if (!bs?.Tooltip) return;

  document.querySelectorAll('[data-bs-toggle="tooltip"]').forEach((el) => {
    bs.Tooltip.getOrCreateInstance(
      el,
      el.dataset.bsOffset ? {} : { offset: [0, 6] },
    );
  });

  document.querySelectorAll('[data-overflow-tooltip="true"]').forEach((el) => {
    el.addEventListener("mouseenter", () => {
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

    el.addEventListener("mouseleave", () => {
      const instance = bs.Tooltip.getInstance(el);
      if (instance) instance.hide();
    });
  });
});

document.addEventListener("turbo:before-cache", () => {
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
