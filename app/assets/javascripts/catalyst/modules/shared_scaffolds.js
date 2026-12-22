import intlTelInput from "intl-tel-input";

import { initializeComponents } from "catalyst/modules/initialize_components";
import { dataValue, delegate, hide, queryAll, show } from "catalyst/utils/dom";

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

// Longer than a plain toast, so there is time to click the action.
const ACTION_TOAST_DELAY_MS = 6000;

window.toastMessage = function (message, type = "success", action = null) {
  if (!message) return;

  const isError = type === "error";
  const container = document.createElement("div");
  container.className =
    "toast-container ct-toast-container position-fixed bottom-0 end-0 p-5";
  const toast = document.createElement("div");
  toast.className = `toast theme-${isError ? "danger" : "success"}`;
  toast.setAttribute("role", isError ? "alert" : "status");
  toast.setAttribute("aria-live", isError ? "assertive" : "polite");
  toast.setAttribute("aria-atomic", "true");
  toast.dataset.behaviour = "toast";
  toast.dataset.controller = "toast";
  const row = document.createElement("div");
  row.className = "d-flex align-items-center";
  const body = document.createElement("div");
  body.className = "toast-body d-flex align-items-center gap-2 flex-grow-1";
  const text = document.createElement("div");
  // Messages come from server responses; set them as text, not markup.
  text.textContent = message;
  body.append(text);
  const close = document.createElement("button");
  close.type = "button";
  close.className = "btn-close me-3 flex-shrink-0";
  close.dataset.bsDismiss = "toast";
  close.setAttribute("aria-label", "Close");
  row.append(body);
  if (action) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "btn btn-link toast-action";
    button.dataset.behaviour = "toast-action";
    button.dataset.bsDismiss = "toast";
    button.textContent = action.label;
    row.append(button);
    toast.dataset.bsDelay = ACTION_TOAST_DELAY_MS;
  }
  row.append(close);
  toast.append(row);
  container.append(toast);

  document
    .querySelectorAll('[data-behaviour="flash-container"]')
    .forEach((flashContainer) => {
      // cloneNode drops event listeners, so the action is attached to each copy.
      const copy = container.cloneNode(true);
      copy
        .querySelector('[data-behaviour="toast-action"]')
        ?.addEventListener("click", action.onClick, { once: true });
      flashContainer.replaceChildren(copy);
    });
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

const initializeRenderedFields = () => {
  initializeComponents();
  intlTelInputInitialization();
};

// Failed form saves re-render without a visit, so no turbo:load follows;
// initializeRenderedFields is idempotent.
document.addEventListener("turbo:render", initializeRenderedFields);

// Streams can add fields too, e.g. a drawer form or "Submit and add another".
document.addEventListener("turbo:before-stream-render", (event) => {
  const render = event.detail.render;
  event.detail.render = async (stream) => {
    await render(stream);
    initializeRenderedFields();
  };
});

const defaultPhoneCountry = () =>
  document.querySelector('meta[name="catalyst-default-phone-country"]')
    ?.content || "us";

const intlTelInputInitialization = () => {
  const telInputs = document.querySelectorAll("[type=tel]");
  if (!telInputs.length) return;

  telInputs.forEach((input) => {
    if (input.itiInstance) return;

    const nationalMode = dataValue(input, "national-mode") || true;
    const formatAsYouType = dataValue(input, "format-as-you-type") || true;
    const formatOnDisplay = dataValue(input, "format-on-display") || true;
    const separateDialCode = dataValue(input, "separate-dial-code") || false;
    const requestedCountry = dataValue(input, "initial-country");
    const initialCountry =
      requestedCountry && requestedCountry !== "auto"
        ? requestedCountry
        : defaultPhoneCountry();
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
