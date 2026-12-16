import intlTelInput from "intl-tel-input";

import { addComboboxOption } from "catalyst/controllers/select_controller";
import { initializeComponents } from "catalyst/modules/initialize_components";
import { dataValue, delegate, hide, queryAll, show } from "catalyst/utils/dom";

$.ajaxSetup({
  headers: {
    "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
  },
});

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

$(document).on("click", '[data-behaviour="offcanvas"]', function (e) {
  e.preventDefault();
  const drawerFetchUrl = $(this).attr("data-drawer-fetch-url");
  const drawerContainer = $("[data-behaviour='ct-drawer-container']");

  if (!drawerFetchUrl || !drawerContainer) return;

  $.ajax({
    url: drawerFetchUrl,
    method: "GET",
    success(response) {
      drawerContainer.html(response);
      const drawerForm = new bootstrap.Drawer(
        drawerContainer.children().first()[0],
      );
      drawerForm.show();
      initializeComponents();
      intlTelInputInitialization();
      handleDrawerFormSubmission(drawerForm, drawerFetchUrl);
    },
    error(error) {
      console.error("Error:", error);
    },
  });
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

$(document).on("click", '[data-bs-dismiss="drawer"]', () => {
  $(document).off("submit", "[data-is-drawer-form='true']");
});

function handleDrawerFormSubmission(drawerForm, drawerFetchUrl) {
  $(document).on("submit", "[data-is-drawer-form='true']", function (e) {
    e.preventDefault();
    const form = this;
    const commitAction = $(form).find('input[name="commit_action"]').val();
    let url = $(form).attr("action");
    if (url.charAt(url.length - 1) === "/") {
      url = url.slice(0, -1);
    }
    $.ajaxSetup({
      headers: {
        "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
      },
    });
    const isMultipart = $(form).attr("enctype") === "multipart/form-data";
    const ajaxOptions = {
      url,
      method: $(form).attr("method"),
      dataType: "json",
      data: null,
      success(response) {
        $('[data-behavior="flag-alert"]').addClass("hidden");
        const drawerEl = $("[data-behavior='ct-drawer']");
        const fromFieldId = drawerEl.attr("data-from-field-id");
        const fromFieldName = drawerEl.attr("data-from-field-name");
        window.toastMessage(
          response?.message || "Form was successfully submitted",
        );
        if (fromFieldId) {
          let fromFields = $(`#${fromFieldId}`);
          if (!fromFields.length && fromFieldName) {
            fromFields = $(`[id$="_${fromFieldName}"]`);
          }
          fromFields.each(function () {
            const el = this;
            if (el.matches(".combobox-toggle")) {
              addComboboxOption(el, response?.data?.id, response?.data?.name);
            }
          });
        }
        if (commitAction === "submit_and_add_another") {
          reloadDrawerForm(drawerEl[0], drawerFetchUrl);
          return;
        }
        drawerForm.hide();
        $(document).off("submit", "[data-is-drawer-form='true']");
      },
      error(error) {
        window.ctFormValidationController?.resetButtons(form);
        $('[data-behavior="flag-alert"]').removeClass("hidden");
        $('[data-behavior="error-list"]').html(error?.responseJSON?.message);
      },
    };
    if (isMultipart) {
      ajaxOptions.data = new FormData(form);
      ajaxOptions.contentType = false;
      ajaxOptions.processData = false;
      $.ajax(ajaxOptions);
    } else {
      ajaxOptions.data = $(form).serialize();
      $.ajax(ajaxOptions);
    }
  });
}

function reloadDrawerForm(drawerElement, drawerFetchUrl) {
  if (!drawerElement || !drawerFetchUrl) return;

  $.ajax({
    url: drawerFetchUrl,
    method: "GET",
    success(response) {
      const replacement = new DOMParser()
        .parseFromString(response, "text/html")
        .querySelector("[data-behavior='ct-drawer']");
      if (!replacement) {
        window.ctFormValidationController?.resetButtons(
          drawerElement.querySelector("form"),
        );
        return;
      }
      drawerElement.replaceChildren(...replacement.childNodes);
      initializeComponents();
      intlTelInputInitialization();
    },
    error(error) {
      console.error("Error:", error);
      window.ctFormValidationController?.resetButtons(
        drawerElement.querySelector("form"),
      );
      window.toastMessage(
        "Error reloading the form. Please close and reopen the drawer.",
        "error",
      );
    },
  });
}

window.toastMessage = function (message, type = "success") {
  if (!message) return;

  // Same markup as Catalyst::UI::Toast::Component (app/components/catalyst/ui/toast).
  const isError = type === "error";
  const theme = isError ? "danger" : "success";
  const liveRegion = isError
    ? 'role="alert" aria-live="assertive"'
    : 'role="status" aria-live="polite"';
  const toastHtml = `
    <div class="toast-container ct-toast-container position-fixed bottom-0 end-0 p-5">
      <div class="toast theme-${theme}" ${liveRegion} aria-atomic="true" data-behaviour="drawer-toast">
        <div class="d-flex align-items-center">
          <div class="toast-body d-flex align-items-center gap-2 flex-grow-1">
            <div>${message}</div>
          </div>
          <button type="button" class="btn-close me-3 flex-shrink-0" data-bs-dismiss="toast" aria-label="Close"></button>
        </div>
      </div>
    </div>
  `;
  $('[data-behaviour="flash-container"]').html(toastHtml);

  // Automatically show the toast
  const bsToast = $('[data-behaviour="drawer-toast"]')[0];
  if (bsToast) {
    const toast = new bootstrap.Toast(bsToast, {
      autohide: true,
      delay: 3000,
    });
    toast.show();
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

$(document).on("submit", "[data-behaviour='change-password']", function (e) {
  e.preventDefault();
  const form = $(this);
  const password = form.find("input[name='password']").val();
  const password_confirmation = form
    .find("input[name='password_confirmation']")
    .val();
  const current_password = form.find("input[name='current_password']").val();
  $.ajaxSetup({
    headers: {
      "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
    },
  });
  if (!password || !password_confirmation) {
    $("[data-behaviour='change-password-error']")
      .removeClass("hidden")
      .html("Passwords are required");
    return;
  }
  $.ajax({
    url: "/update_password",
    method: "POST",
    data: {
      current_password,
      password,
      password_confirmation,
    },
    success(response) {
      const modal = bootstrap.Dialog.getInstance(form.closest(".dialog")[0]);
      modal.hide();
      toastMessage(response?.message, "success");
      setTimeout(() => {
        window.location.reload();
      }, 1000);
    },
    error(error) {
      $("[data-behaviour='change-password-error']")
        .removeClass("hidden")
        .html(error?.responseJSON?.message);
    },
  });
});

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
