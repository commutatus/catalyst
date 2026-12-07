import intlTelInput from "intl-tel-input";

import { addComboboxOption } from "catalyst/controllers/select_controller";
import { initializeComponents } from "catalyst/modules/initialize_components";
import { dataValue, delegate, hide, queryAll, show } from "catalyst/utils/dom";
import { requestHTML, requestJSON } from "catalyst/utils/request";

delegate("keypress", "[data-behaviour='decimal-only']", (event) => {
  const charCode = event.which || event.keyCode;
  if (
    charCode > 31 &&
    charCode !== 46 &&
    charCode !== 45 &&
    (charCode < 48 || charCode > 57)
  )
    event.preventDefault();
});

// focusout, not blur: blur doesn't bubble, so it can't be delegated.
delegate(
  "keypress keyup focusout",
  "[data-behaviour='integer-only']",
  (event, input) => {
    input.value = input.value.replace(/[^\d].-+/, "");
    if ((event.which < 48 || event.which > 57) && event.which !== 45) {
      event.preventDefault();
    }
  },
);

const INDEX_TABLE_ROW_HOVER_CLASS = "row-hover";

function showRowActions(row) {
  queryAll(".row-action-tool", row).forEach(show);
}

function hideRowActions(row) {
  queryAll(".row-action-tool", row).forEach(hide);
}

// mouseenter/mouseleave don't bubble; a capture listener sees them for every
// element, so only act when the row itself is entered or left.
document.addEventListener(
  "mouseenter",
  (event) => {
    const row = event.target;
    if (!(row instanceof Element) || !row.matches(".body-row")) return;
    row.classList.add(INDEX_TABLE_ROW_HOVER_CLASS);
    showRowActions(row);
  },
  true,
);

document.addEventListener(
  "mouseleave",
  (event) => {
    const row = event.target;
    if (!(row instanceof Element) || !row.matches(".body-row")) return;
    row.classList.remove(INDEX_TABLE_ROW_HOVER_CLASS);
    // Don't hide if dropdown is currently open/active
    if (!row.querySelector(".table-action-dropdown.show")) {
      hideRowActions(row);
    }
  },
  true,
);

// Optimized scroll management using CSS classes and requestAnimationFrame
let scrollManageFrame = null;

// Helper function to check if any dropdowns are open and manage scroll
function manageTableScroll() {
  if (scrollManageFrame) return;
  scrollManageFrame = requestAnimationFrame(() => {
    queryAll(".table-wrapper")
      .filter((wrapper) => wrapper.querySelector(".row-action-cell"))
      .forEach((wrapper) => {
        const hasOpenDropdown = Boolean(
          wrapper.querySelector(".table-action-dropdown.show"),
        );
        wrapper.classList.toggle("scroll-disabled", hasOpenDropdown);
      });
    scrollManageFrame = null;
  });
}

const ROW_ACTION_MENU_TOGGLE = '.row-action-cell [data-bs-toggle="menu"]';

// Show actions when dropdown is opened
delegate("show.bs.menu", ROW_ACTION_MENU_TOGGLE, (_event, toggle) => {
  const row = toggle.closest(".body-row");
  if (row) showRowActions(row);
  toggle.closest(".row-action-cell")?.classList.add("dropdown-open");
});

// Prevent scrolling when dropdown is open - this fires after show class is added
delegate("shown.bs.menu", ROW_ACTION_MENU_TOGGLE, () => manageTableScroll());

delegate("hide.bs.menu", ROW_ACTION_MENU_TOGGLE, (_event, toggle) => {
  toggle.closest(".row-action-cell")?.classList.remove("dropdown-open");
});

delegate("hidden.bs.menu", ROW_ACTION_MENU_TOGGLE, (_event, toggle) => {
  const row = toggle.closest(".body-row");

  // Check for other open dropdowns - this fires after dropdown is fully closed
  // so if another dropdown is opening, it will have the show class by now
  manageTableScroll();

  // Small delay to check if mouse is still hovering
  setTimeout(() => {
    if (row && !row.classList.contains(INDEX_TABLE_ROW_HOVER_CLASS)) {
      hideRowActions(row);
    }
  }, 100);
});

// Handle click outside to close dropdown and hide actions
document.addEventListener("click", (event) => {
  if (event.target.closest?.(".row-action-cell")) return;

  queryAll(".table-action-dropdown.show").forEach((dropdown) => {
    const rowActionCell = dropdown.closest(".row-action-cell");
    if (!rowActionCell) return;

    const toggle = Array.from(dropdown.parentElement.children).find(
      (sibling) =>
        sibling !== dropdown && sibling.matches('[data-bs-toggle="menu"]'),
    );
    if (toggle) bootstrap.Menu.getInstance(toggle)?.hide();

    // Hide actions if not hovering
    const row = rowActionCell.closest(".body-row");
    if (row && !row.classList.contains(INDEX_TABLE_ROW_HOVER_CLASS)) {
      hideRowActions(row);
    }
  });

  manageTableScroll();
});

const DRAWER_FORM = "[data-is-drawer-form='true']";

// The drawer that is open, and the URL its form was loaded from (reused by
// "Submit and add another" to fetch a fresh form).
let openDrawer = null;

function parseHTML(html) {
  return new DOMParser().parseFromString(html, "text/html").body;
}

delegate("click", '[data-behaviour="offcanvas"]', async (event, trigger) => {
  event.preventDefault();
  const fetchUrl = trigger.getAttribute("data-drawer-fetch-url");
  const container = document.querySelector(
    "[data-behaviour='ct-drawer-container']",
  );
  if (!fetchUrl || !container) return;

  try {
    const html = await requestHTML(fetchUrl);
    container.replaceChildren(...parseHTML(html).childNodes);
    const drawer = new bootstrap.Drawer(container.firstElementChild);
    drawer.show();
    openDrawer = { drawer, fetchUrl };
    initializeComponents();
    intlTelInputInitialization();
  } catch (error) {
    console.error("Error:", error);
  }
});

document.addEventListener("turbo:load", () => {
  const hash = window.location.hash;
  if (hash && hash.startsWith("#row-")) {
    const row = document.querySelector(hash);
    if (row) {
      row.scrollIntoView({ behavior: "smooth", block: "center" });
    }
  }
});

delegate("hide.bs.dialog", ".dialog", (_event, dialog) => {
  queryAll(
    '[data-behaviour="modal-error-container"], [data-behaviour="modal-success-container"]',
    dialog,
  ).forEach((container) => container.replaceChildren());
});

delegate("click", '[data-bs-dismiss="drawer"]', () => {
  openDrawer = null;
});

function showDrawerError(message) {
  document
    .querySelectorAll('[data-behavior="flag-alert"]')
    .forEach((alert) => alert.classList.remove("hidden"));
  document.querySelectorAll('[data-behavior="error-list"]').forEach((list) => {
    list.textContent = message ?? "";
  });
}

function addCreatedRecordToSourceField(drawerElement, record) {
  const fromFieldId = drawerElement?.getAttribute("data-from-field-id");
  const fromFieldName = drawerElement?.getAttribute("data-from-field-name");
  if (!fromFieldId) return;

  let fromFields = queryAll(`#${CSS.escape(fromFieldId)}`);
  if (!fromFields.length && fromFieldName) {
    fromFields = queryAll(`[id$="_${CSS.escape(fromFieldName)}"]`);
  }
  fromFields
    .filter((field) => field.matches(".combobox-toggle"))
    .forEach((field) => addComboboxOption(field, record?.id, record?.name));
}

async function submitDrawerForm(form) {
  const commitAction = form.querySelector('input[name="commit_action"]')?.value;
  const url = (form.getAttribute("action") ?? "").replace(/\/$/, "");
  const formData = new FormData(form);
  const body =
    form.getAttribute("enctype") === "multipart/form-data"
      ? formData
      : new URLSearchParams(formData);

  let result;
  try {
    result = await requestJSON(url, {
      method: form.getAttribute("method") ?? "post",
      body,
    });
  } catch {
    result = { ok: false, data: null };
  }

  if (!result.ok) {
    window.ctFormValidationController?.resetButtons(form);
    showDrawerError(result.data?.message);
    return;
  }

  document
    .querySelectorAll('[data-behavior="flag-alert"]')
    .forEach((alert) => alert.classList.add("hidden"));
  const drawerElement = document.querySelector("[data-behavior='ct-drawer']");
  window.toastMessage(
    result.data?.message || "Form was successfully submitted",
  );
  addCreatedRecordToSourceField(drawerElement, result.data?.data);

  if (commitAction === "submit_and_add_another") {
    reloadDrawerForm(drawerElement, openDrawer?.fetchUrl);
    return;
  }
  openDrawer?.drawer.hide();
  openDrawer = null;
}

delegate("submit", DRAWER_FORM, (event, form) => {
  event.preventDefault();
  submitDrawerForm(form);
});

async function reloadDrawerForm(drawerElement, drawerFetchUrl) {
  if (!drawerElement || !drawerFetchUrl) return;

  try {
    const replacement = parseHTML(
      await requestHTML(drawerFetchUrl),
    ).querySelector("[data-behavior='ct-drawer']");
    if (!replacement) {
      window.ctFormValidationController?.resetButtons(
        drawerElement.querySelector("form"),
      );
      return;
    }
    drawerElement.replaceChildren(...replacement.childNodes);
    initializeComponents();
    intlTelInputInitialization();
  } catch (error) {
    console.error("Error:", error);
    window.ctFormValidationController?.resetButtons(
      drawerElement.querySelector("form"),
    );
    window.toastMessage(
      "Error reloading the form. Please close and reopen the drawer.",
      "error",
    );
  }
}

window.toastMessage = function (message, type = "success") {
  if (!message) return;

  const toastClass = type === "error" ? "toast-danger" : "toast-success";
  const container = document.createElement("div");
  container.className = "ct-toast-container";
  const toast = document.createElement("div");
  toast.className = `toast ${toastClass}`;
  toast.setAttribute("role", "alert");
  toast.setAttribute("aria-live", "assertive");
  toast.setAttribute("aria-atomic", "true");
  toast.dataset.behaviour = "drawer-toast";
  const row = document.createElement("div");
  row.className = "d-flex";
  const body = document.createElement("div");
  body.className = "toast-body";
  // Messages come from server responses; set them as text, not markup.
  body.textContent = message;
  const close = document.createElement("button");
  close.type = "button";
  close.className = "btn-close me-3 m-auto";
  close.dataset.bsDismiss = "toast";
  close.setAttribute("aria-label", "Close");
  row.append(body, close);
  toast.append(row);
  container.append(toast);

  document
    .querySelectorAll('[data-behaviour="flash-container"]')
    .forEach((flashContainer) =>
      flashContainer.replaceChildren(container.cloneNode(true)),
    );

  const bsToast = document.querySelector('[data-behaviour="drawer-toast"]');
  if (bsToast) {
    new bootstrap.Toast(bsToast, { autohide: true, delay: 3000 }).show();
  }
};

// Rows added or cloned by the ct-nested-forms controller may hold phone inputs.
document.addEventListener("ct-nested-forms:added", () =>
  intlTelInputInitialization(),
);
document.addEventListener("ct-nested-forms:cloned", () =>
  intlTelInputInitialization(),
);

document.addEventListener("turbo:load", () => {
  intlTelInputInitialization();
});

function showChangePasswordError(message) {
  document
    .querySelectorAll("[data-behaviour='change-password-error']")
    .forEach((alert) => {
      alert.classList.remove("hidden");
      alert.textContent = message ?? "";
    });
}

delegate(
  "submit",
  "[data-behaviour='change-password']",
  async (event, form) => {
    event.preventDefault();
    const value = (name) =>
      form.querySelector(`input[name='${name}']`)?.value ?? "";
    const password = value("password");
    const passwordConfirmation = value("password_confirmation");
    if (!password || !passwordConfirmation) {
      showChangePasswordError("Passwords are required");
      return;
    }

    const body = new URLSearchParams({
      current_password: value("current_password"),
      password,
      password_confirmation: passwordConfirmation,
    });
    let result;
    try {
      result = await requestJSON("/update_password", { method: "POST", body });
    } catch {
      result = { ok: false, data: null };
    }
    if (!result.ok) {
      showChangePasswordError(result.data?.message);
      return;
    }

    bootstrap.Dialog.getInstance(form.closest(".dialog"))?.hide();
    toastMessage(result.data?.message, "success");
    setTimeout(() => {
      window.location.reload();
    }, 1000);
  },
);

const intlTelInputInitialization = () => {
  const telInputs = document.querySelectorAll("[type=tel]");
  if (!telInputs.length) return;

  telInputs.forEach((input) => {
    if (input.itiInstance) return;

    const nationalMode = dataValue(input, "national-mode") || true;
    const formatAsYouType = dataValue(input, "format-as-you-type") || true;
    const formatOnDisplay = dataValue(input, "format-on-display") || true;
    const separateDialCode = dataValue(input, "separate-dial-code") || false;
    const initialCountry = dataValue(input, "initial-country") || "auto";
    const onlyCountries = dataValue(input, "only-countries") || [];
    const excludeCountries = dataValue(input, "exclude-countries") || [];
    // Store the original value if it exists (from database, includes country code)
    const originalValue = input.value;

    const iti = intlTelInput(input, {
      dropdownContainer: document.body,
      formatAsYouType: [true, "true"].includes(formatAsYouType),
      formatOnDisplay: [true, "true"].includes(formatOnDisplay),
      strictMode: true,
      nationalMode: [true, "true"].includes(nationalMode),
      geoIpLookup: (callback) => {
        fetch("https://ipapi.co/json")
          .then((res) => res.json())
          .then((data) => callback(data.country_code))
          .catch(() => callback("us"));
      },
      loadUtils: () => import("intl-tel-input-utils"),
      initialCountry,
      separateDialCode: [true, "true"].includes(separateDialCode),
      onlyCountries,
      excludeCountries,
    });

    input.itiInstance = iti;

    // If there was an original value with country code, set it and display national format
    if (originalValue?.startsWith?.("+")) {
      iti.setNumber(originalValue);
    }

    const phoneFloatingWrapper = input.closest(".nested-phone-floating");
    if (phoneFloatingWrapper) {
      const togglePhoneLabel = () => {
        if (input.value.trim().length > 0) {
          phoneFloatingWrapper.classList.add("active");
        } else {
          phoneFloatingWrapper.classList.remove("active");
        }
      };
      togglePhoneLabel();
      input.addEventListener("focus", () =>
        phoneFloatingWrapper.classList.add("active"),
      );
      input.addEventListener("blur", togglePhoneLabel);
      input.addEventListener("input", togglePhoneLabel);
    }

    const updateMaxLength = () => {
      input.setAttribute("maxlength", 15);
    };

    input.addEventListener("countrychange", updateMaxLength);

    input.addEventListener("paste", (e) => {
      const pasted = (e.clipboardData || window.clipboardData).getData("text");
      if (pasted?.startsWith?.("+")) {
        e.preventDefault();
        iti.setNumber(pasted);
      }
    });

    updateMaxLength();
  });

  // Handle scroll on panel-area containers to close dropdown
  // As per intl-tel-input troubleshooting: https://github.com/jackocnr/intl-tel-input#troubleshooting
  const scrollingElements = document.querySelectorAll(".panel-area");
  scrollingElements.forEach((scrollingElement) => {
    scrollingElement.addEventListener("scroll", () => {
      const e = document.createEvent("Event");
      e.initEvent("scroll", true, true);
      window.dispatchEvent(e);
    });
  });
};

const itiObserver = new MutationObserver(() => intlTelInputInitialization());
itiObserver.observe(document.body, { childList: true, subtree: true });
