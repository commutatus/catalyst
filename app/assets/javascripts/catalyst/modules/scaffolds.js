import "@rails/actiontext";
import "bootstrap";
import jQuery from "jquery";
import "lexxy";
import LocalTime from "local-time";

import {
  initializeComboboxes,
  initializeVisibleColumnsSortable,
} from "catalyst/modules/initialize_components";
import { delegate, queryAll } from "catalyst/utils/dom";
import { markViewChanged } from "catalyst/utils/view_state";

window.jQuery = jQuery;
window.$ = jQuery;

document.addEventListener("turbo:load", () => {
  initializeComboboxes();

  // scroll to bottom of comments
  const list = document.querySelector("[data-behaviour='comments-wrapper']");
  if (list) {
    setTimeout(() => {
      list.scrollTop = list.scrollHeight;
    }, 50);
  }

  // scroll to top if there are form validation errors
  document
    .querySelector(".flag-alert, .alert.theme-danger")
    ?.scrollIntoView({ behavior: "smooth", block: "start" });

  LocalTime.start();

  const bsToast = document.querySelector('[data-behaviour="toast"]');
  if (bsToast) {
    const toast = new bootstrap.Toast(bsToast);
    toast.show();
  }

  initializeVisibleColumnsSortable();
});

const PROFILE_POPUP = '[data-behaviour="profile-popup"]';
const PROFILE_POPUP_TOGGLE = '[data-behaviour="toggle-profile-popup"]';

delegate("click", PROFILE_POPUP_TOGGLE, () => {
  queryAll(PROFILE_POPUP).forEach((popup) => popup.classList.toggle("hidden"));
});

document.addEventListener("click", (event) => {
  if (event.target.closest?.(PROFILE_POPUP_TOGGLE)) return;
  queryAll(PROFILE_POPUP).forEach((popup) => {
    if (!popup.contains(event.target)) popup.classList.add("hidden");
  });
});

const PERMISSION_CHECK_BOX = '[data-behaviour="permission-check-box"]';
const PERMISSION_CHECK_ALL = '[data-behaviour="permission-check-all"]';

function setChecked(root, selector, checked) {
  queryAll(selector, root).forEach((checkbox) => {
    checkbox.checked = checked;
  });
}

function toggleSelectTags(root, show) {
  queryAll(".ct-select-tag", root).forEach((tag) => {
    tag.classList.toggle("hidden", !show);
  });
}

delegate("click", PERMISSION_CHECK_BOX, (_event, checkbox) => {
  const formCheck = checkbox.closest(".permission-check");
  if (formCheck) toggleSelectTags(formCheck, checkbox.checked);

  const formField = checkbox.closest(".form-field");
  if (!formField) return;
  const allChecked = queryAll(PERMISSION_CHECK_BOX, formField).every(
    (box) => box.checked,
  );
  setChecked(formField, PERMISSION_CHECK_ALL, allChecked);
});

delegate("click", PERMISSION_CHECK_ALL, (_event, checkAll) => {
  const formField = checkAll.closest(".form-field");
  if (!formField) return;
  setChecked(formField, PERMISSION_CHECK_BOX, checkAll.checked);
  toggleSelectTags(formField, checkAll.checked);
});

delegate("change", '[data-behaviour="permission-toggle"]', (_event, toggle) => {
  const targetName = toggle.id.replace("toggle-", "");
  queryAll(`[data-target="${CSS.escape(targetName)}"]`).forEach((formInner) => {
    if (!toggle.checked) {
      setChecked(formInner, PERMISSION_CHECK_ALL, false);
      setChecked(formInner, PERMISSION_CHECK_BOX, false);
      toggleSelectTags(formInner, false);
    }
    formInner.classList.toggle("hidden");
  });
});

delegate("input", '[data-behaviour="permission-search"]', (_event, input) => {
  const searchText = input.value.toLowerCase();
  queryAll(
    '[data-section="permission-models-wrapper"] [data-section="permission-model-item"]',
  ).forEach((item) => {
    const name =
      item
        .querySelector('[data-section="permission-model-name"]')
        ?.textContent.toLowerCase() ?? "";
    item.style.display = name.includes(searchText) ? "" : "none";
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

delegate(
  "click",
  "[data-behaviour='kanban-view'], [data-behaviour='card-view'], [data-behaviour='calendar-view']",
  (_event, button) => {
    const url = new URL(window.location.href);
    const viewType = button.dataset.behaviour.split("-")[0];
    url.searchParams.delete("view_type");
    if (viewType === "kanban" || viewType === "calendar")
      url.searchParams.delete("page");
    url.searchParams.delete("calendar_day");
    url.searchParams.set("view_type", viewType);
    markViewChanged();
    window.location.replace(url.toString());
  },
);

delegate("click", "[data-behaviour='table-view']", () => {
  const url = new URL(window.location.href);
  url.searchParams.delete("view_type");
  url.searchParams.delete("calendar_day");
  markViewChanged();
  window.location.replace(url.toString());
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
