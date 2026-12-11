import intlTelInput from "intl-tel-input";

import { addComboboxOption } from "catalyst/controllers/select_controller";
import { markFormSaved } from "catalyst/controllers/unsaved_changes_controller";
import { initializeComponents } from "catalyst/modules/initialize_components";

$.ajaxSetup({
  headers: {
    "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
  },
});

$(document).on(
  "keypress keyup blur",
  "[data-behaviour='decimal-only']",
  (e) => {
    const charCode = e.which ? e.which : e.keyCode;
    if (
      charCode > 31 &&
      charCode !== 46 &&
      charCode !== 45 &&
      (charCode < 48 || charCode > 57)
    )
      return false;
    return true;
  },
);

$(document).on(
  "keypress keyup blur",
  "[data-behaviour='integer-only']",
  function (event) {
    $(this).val(
      $(this)
        .val()
        .replace(/[^\d].-+/, ""),
    );
    if ((event.which < 48 || event.which > 57) && event.which !== 45) {
      event.preventDefault();
    }
  },
);

const INDEX_TABLE_ROW_HOVER_CLASS = "row-hover";

// Enhanced table row action dropdown behavior
$(document).on("mouseenter", ".body-row", function () {
  $(this).addClass(INDEX_TABLE_ROW_HOVER_CLASS);
  $(this).find(".row-action-tool").show();
});

$(document).on("mouseleave", ".body-row", function () {
  const $row = $(this);
  const $dropdown = $row.find(".table-action-dropdown");
  $row.removeClass(INDEX_TABLE_ROW_HOVER_CLASS);

  // Don't hide if dropdown is currently open/active
  if (!$dropdown.hasClass("show")) {
    $row.find(".row-action-tool").hide();
  }
});

// Optimized scroll management using CSS classes and requestAnimationFrame
let scrollManageFrame = null;

// Helper function to check if any dropdowns are open and manage scroll
function manageTableScroll() {
  // Use requestAnimationFrame for smooth, batched updates
  if (!scrollManageFrame) {
    scrollManageFrame = requestAnimationFrame(() => {
      // Cache the query for table wrappers
      const $tableWrappers = $(".table-wrapper").has(".row-action-cell");

      $tableWrappers.each(function () {
        const $tableWrapper = $(this);
        const hasOpenDropdown =
          $tableWrapper.find(".table-action-dropdown.show").length > 0;
        const hasScrollDisabled = $tableWrapper.hasClass("scroll-disabled");

        // Only toggle class if state actually needs to change
        // Using CSS classes instead of inline styles for better performance
        if (hasOpenDropdown && !hasScrollDisabled) {
          $tableWrapper.addClass("scroll-disabled");
        } else if (!hasOpenDropdown && hasScrollDisabled) {
          $tableWrapper.removeClass("scroll-disabled");
        }
      });

      scrollManageFrame = null;
    });
  }
}

// Bootstrap 6 dispatches its events (show.bs.menu, hidden.bs.dialog, ...) as native
// DOM events only. jQuery would read "show.bs.menu" as a "show" event in the
// "bs.menu" namespace, so delegate them with addEventListener instead.
const onBootstrapEvent = (eventName, selector, handler) => {
  document.addEventListener(eventName, (event) => {
    const element = event.target.closest?.(selector);
    if (element) handler.call(element, event);
  });
};

// Show actions when dropdown is opened
onBootstrapEvent(
  "show.bs.menu",
  '.row-action-cell [data-bs-toggle="menu"]',
  function () {
    const $row = $(this).closest(".body-row");
    $row.find(".row-action-tool").show();
    $(this).closest(".row-action-cell").addClass("dropdown-open");
  },
);

// Handle after dropdown is fully shown
onBootstrapEvent(
  "shown.bs.menu",
  '.row-action-cell [data-bs-toggle="menu"]',
  () => {
    // Prevent scrolling when dropdown is open - this fires after show class is added
    manageTableScroll();
  },
);

// Hide actions when dropdown is closed (unless hovering)
onBootstrapEvent(
  "hide.bs.menu",
  '.row-action-cell [data-bs-toggle="menu"]',
  function () {
    const $cell = $(this).closest(".row-action-cell");
    // Remove dropdown-open class immediately
    $cell.removeClass("dropdown-open");
  },
);

// Handle after dropdown is fully hidden
onBootstrapEvent(
  "hidden.bs.menu",
  '.row-action-cell [data-bs-toggle="menu"]',
  function () {
    const $row = $(this).closest(".body-row");

    // Check for other open dropdowns - this fires after dropdown is fully closed
    // so if another dropdown is opening, it will have the show class by now
    manageTableScroll();

    // Small delay to check if mouse is still hovering
    setTimeout(() => {
      if (!$row.hasClass(INDEX_TABLE_ROW_HOVER_CLASS)) {
        $row.find(".row-action-tool").hide();
      }
    }, 100);
  },
);

// Handle click outside to close dropdown and hide actions
$(document).on("click", (e) => {
  const $target = $(e.target);

  // If click is outside any row action dropdown
  if (!$target.closest(".row-action-cell").length) {
    $(".table-action-dropdown.show").each(function () {
      const $dropdown = $(this);
      const $rowActionCell = $dropdown.closest(".row-action-cell");
      if (!$rowActionCell.length) {
        return;
      }

      const $row = $rowActionCell.closest(".body-row");

      // Close the dropdown
      const dropdownInstance = bootstrap.Menu.getInstance(
        $dropdown.siblings('[data-bs-toggle="menu"]')[0],
      );
      if (dropdownInstance) {
        dropdownInstance.hide();
      }

      // Hide actions if not hovering
      if (!$row.hasClass(INDEX_TABLE_ROW_HOVER_CLASS)) {
        $row.find(".row-action-tool").hide();
      }
    });

    // Check and manage scroll after closing dropdowns
    manageTableScroll();
  }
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

$(document).on("turbo:load", () => {
  const hash = window.location.hash;
  if (hash && hash.startsWith("#row-")) {
    const row = document.querySelector(hash);
    if (row) {
      row.scrollIntoView({ behavior: "smooth", block: "center" });
    }
  }
});

onBootstrapEvent("hide.bs.dialog", ".dialog", function () {
  const alertContainers = $(this).find(
    '[data-behaviour="modal-error-container"], [data-behaviour="modal-success-container"]',
  );
  if (alertContainers.length) {
    alertContainers.html("");
  }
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
        markFormSaved(form);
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

  const toastClass = type === "error" ? "toast-danger" : "toast-success";
  const toastHtml = ` 
    <div class="ct-toast-container">
      <div class="toast ${toastClass}" role="alert" aria-live="assertive" aria-atomic="true"  data-behaviour="drawer-toast">
        <div class="d-flex">
          <div class="toast-body">${message}</div>
          <button type="button" class="btn-close me-3 m-auto" data-bs-dismiss="toast" aria-label="Close"></button>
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

$(document).ready(() => {
  $(".nested-field-wrapper").each(function () {
    replaceAccordionTitle($(this));
  });
});

const replaceAccordionTitle = function (element) {
  let i = 0;
  const table_name = $(element).data("table-name");
  const model_name = $(element).data("model-name");
  $(element)
    .find(`[data-card-name='${table_name}']`)
    .each(function () {
      i++;
      const accordion_title = `${model_name} ${i}`;
      const accordion_id = `${table_name}-${i}`;
      $(this).find(".card-title").text(accordion_title);
      $(this).find(".card-title").attr("data-bs-target", `#${accordion_id}`);
      $(this).find(".accordion-collapse").attr("id", accordion_id);
    });
  initializeComponents();
};

$(document).on("turbo:load", () => {
  $(document).on(
    "ct-nested-forms:added ct-nested-forms:initialized",
    ".nested-field-wrapper, .nested-form-table-wrapper",
    function (e) {
      e.stopPropagation();
      replaceAccordionTitle($(this));
      updateSerialNumbers($(this));
      intlTelInputInitialization();
    },
  );

  $(document).on(
    "ct-nested-forms:removed",
    ".nested-field-wrapper, .nested-form-table-wrapper",
    function (e) {
      e.stopPropagation();
      replaceAccordionTitle($(this));
      updateSerialNumbers($(this));
    },
  );

  updateSerialNumbers($(".nested-field-wrapper"));
  intlTelInputInitialization();
});

const updateSerialNumbers = (wrapper) => {
  const visible_elements = $(wrapper).find(".nested-fields:visible");
  const serialNoInputs = visible_elements.find(
    'input[data-ct-id="ct_serial_no"]',
  );
  serialNoInputs.each((index, input) => {
    $(input).val(index + 1);
  });
};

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

    const nationalMode = $(input).data("national-mode") || true;
    const formatAsYouType = $(input).data("format-as-you-type") || true;
    const formatOnDisplay = $(input).data("format-on-display") || true;
    const separateDialCode = $(input).data("separate-dial-code") || false;
    const initialCountry = $(input).data("initial-country") || "auto";
    const onlyCountries = $(input).data("only-countries") || [];
    const excludeCountries = $(input).data("exclude-countries") || [];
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
