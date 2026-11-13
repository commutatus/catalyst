import { initializeComponents } from "cm_admin/modules/initialize_components";
import intlTelInput from "intl-tel-input";

$.ajaxSetup({
  headers: {
    "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
  },
});

$(document).on(
  "keypress keyup blur",
  "[data-behaviour='decimal-only']",
  function (e) {
    var charCode = e.which ? e.which : e.keyCode;
    if (
      charCode > 31 &&
      charCode != 46 &&
      charCode != 45 &&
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
    if ((event.which < 48 || event.which > 57) && event.which != 45) {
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
    scrollManageFrame = requestAnimationFrame(function () {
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
  function () {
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
$(document).on("click", function (e) {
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
  const drawerContainer = $("[data-behaviour='cm-drawer-container']");

  if (!drawerFetchUrl || !drawerContainer) return;

  $.ajax({
    url: drawerFetchUrl,
    method: "GET",
    success: function (response) {
      drawerContainer.html(response);
      const drawerForm = new bootstrap.Drawer(
        drawerContainer.children().first()[0],
      );
      drawerForm.show();
      initializeComponents();
      intlTelInputInitialization();
      handleDrawerFormSubmission(drawerForm);
    },
    error: function (error) {
      console.log("Error:", error);
    },
  });
});

$(document).on("turbo:load", function () {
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

// Fix for Select2 in dynamically loaded modals
onBootstrapEvent("shown.bs.dialog", ".dialog", function (e) {
  const modalElement = $(this);

  modalElement.find(".select-2, select").each(function () {
    if ($(this).hasClass("select2-hidden-accessible")) {
      $(this).select2("destroy");
    }
  });

  modalElement.find(".select-2").each(function () {
    $(this).select2({
      theme: "bootstrap-5",
      dropdownParent: modalElement,
      closeOnSelect: !$(this).prop("multiple"),
    });
  });
});

$(document).on("click", '[data-bs-dismiss="drawer"]', function (e) {
  $(document).off("submit", "[data-is-drawer-form='true']");
});

function handleDrawerFormSubmission(drawerForm) {
  $(document).on("submit", "[data-is-drawer-form='true']", function (e) {
    e.preventDefault();
    let url = $(this).attr("action");
    if (url.charAt(url.length - 1) === "/") {
      url = url.slice(0, -1);
    }
    url = `${url}.json`;
    $.ajaxSetup({
      headers: {
        "X-CSRF-Token": $('meta[name="csrf-token"]').attr("content"),
      },
    });
    const isMultipart = $(this).attr("enctype") === "multipart/form-data";
    const ajaxOptions = {
      url: url,
      method: $(this).attr("method"),
      data: null,
      success: function (response) {
        $('[data-behavior="flag-alert"]').addClass("hidden");
        drawerForm.hide();
        $(document).off("submit", "[data-is-drawer-form='true']");
        const drawerEl = $("[data-behavior='cm-drawer']");
        const fromFieldId = drawerEl.attr("data-from-field-id");
        const fromFieldName = drawerEl.attr("data-from-field-name");
        window.toastMessage(
          response?.message || "Form was successfully submitted",
        );
        if (fromFieldId) {
          let fromFields = $(`#${fromFieldId}`);
          if (!fromFields.length && fromFieldName) {
            fromFields = $(`select[id$="_${fromFieldName}"]`);
          }
          fromFields.each(function () {
            const el = this;
            if (el.tomselect) {
              const ts = el.tomselect;
              const valueField = ts.settings.valueField;
              const labelField = ts.settings.labelField;
              ts.addOption({
                [valueField]: response?.data?.id,
                [labelField]: response?.data?.name,
              });
              ts.refreshOptions(false);
            }
          });
        }
      },
      error: function (error) {
        $('[data-behavior="flag-alert"]').removeClass("hidden");
        $('[data-behavior="error-list"]').html(error?.responseJSON?.message);
      },
    };
    if (isMultipart) {
      ajaxOptions["data"] = new FormData($(this)[0]);
      ajaxOptions["contentType"] = false;
      ajaxOptions["processData"] = false;
      $.ajax(ajaxOptions);
    } else {
      ajaxOptions["data"] = $(this).serialize();
      $.ajax(ajaxOptions);
    }
  });
}

// Shows a toast in the notification stack when the page has one, so flash toasts and
// CmAdmin.notify toasts stack instead of overlapping.
window.showCmToast = function (toast, options = {}) {
  const stack = document.getElementById("cm-notification-stack");
  if (stack && toast.parentElement !== stack) stack.append(toast);
  toast.addEventListener("hidden.bs.toast", () => toast.remove(), {
    once: true,
  });
  bootstrap.Toast.getOrCreateInstance(toast, options).show();
};

// Same markup as CmAdmin::UI::Toast::Component, for messages that only exist in the browser.
window.toastMessage = function (message, type = "success") {
  if (!message) return;

  const [theme, icon] =
    type === "error"
      ? ["danger", "fa fa-exclamation-circle"]
      : ["success", "fa fa-circle-check"];
  const container = document.createElement("div");
  container.className = "cm-toast-container";
  container.innerHTML = `
    <div class="toast cm-notification cm-notification--${theme} theme-${theme}" role="alert" aria-live="assertive" aria-atomic="true" data-behaviour="drawer-toast">
      <div class="cm-notification__icon" aria-hidden="true"><i class="${icon}"></i></div>
      <div class="cm-notification__content"><div class="cm-notification__title">${message}</div></div>
      <button type="button" class="btn-close cm-notification__close" data-bs-dismiss="toast" aria-label="Close"></button>
    </div>
  `;
  $('[data-behaviour="flash-container"]').html(container);
  window.showCmToast(container.firstElementChild, {
    autohide: true,
    delay: 3000,
  });
};

$(document).on("change", '[data-field-type="linked-field"]', function (e) {
  e.stopPropagation();
  const target_url = $(this).data("target-url");
  if (!target_url) return;
  const params = {};
  params[$(this).data("field-name")] = $(this).val();
  const request_url = target_url + "?" + $.param(params);
  $.ajax(request_url, {
    type: "GET",
    success: function (data) {
      apply_response_to_field(data);
    },
    error: function (jqxhr, textStatus, errorThrown) {
      console.log(
        "Something went wrong. Please try again later." + errorThrown,
      );
    },
  });
});

function apply_response_to_field(response) {
  $.each(response["fields"], function (key, value) {
    switch (value["target_type"]) {
      case "select":
        update_options_in_select(value["target_value"]);
        break;
      case "input":
        update_options_input_value(value["target_value"]);
        break;
      case "toggle_visibility":
        toggle_field_visibility(value["target_value"]);
    }
  });
}

function update_options_input_value(field_obj) {
  var input_tag = $("#" + field_obj["table"] + "_" + field_obj["field_name"]);
  input_tag.val(field_obj["field_value"]);
}

function update_options_in_select(field_obj) {
  const select_tag = $(
    "#" + field_obj["table"] + "_" + field_obj["field_name"],
  );
  if (select_tag.length === 0) return;

  const options = field_obj["field_value"].map(function (value) {
    return { value: value[1].toString(), text: value[0].toString() };
  });
  const tom_select = select_tag[0].tomselect;

  if (tom_select) {
    tom_select.clear();
    tom_select.clearOptions();
    tom_select.addOptions(options);
    tom_select.refreshOptions(false);
    return;
  }

  select_tag.empty();
  $.each(options, function (key, option) {
    select_tag.append(
      $("<option></option>").attr("value", option.value).text(option.text),
    );
  });
}

function toggle_field_visibility(field_obj) {
  var element = $("#" + field_obj["table"] + "_" + field_obj["field_name"]);
  element.closest(".form-field").toggleClass("hidden");
}

$(document).ready(function () {
  $(".nested-field-wrapper").each(function () {
    replaceAccordionTitle($(this));
  });
});

var replaceAccordionTitle = function (element) {
  var i = 0;
  var table_name = $(element).data("table-name");
  var model_name = $(element).data("model-name");
  $(element)
    .find("[data-card-name='" + table_name + "']")
    .each(function () {
      i++;
      var accordion_title = model_name + " " + i;
      var accordion_id = table_name + "-" + i;
      $(this).find(".card-title").text(accordion_title);
      $(this)
        .find(".card-title")
        .attr("data-bs-target", "#" + accordion_id);
      $(this).find(".accordion-collapse").attr("id", accordion_id);
    });
  initializeComponents(false);
};

$(document).on("turbo:load", function () {
  $(document).on(
    "cm-nested-forms:added cm-nested-forms:initialized",
    ".nested-field-wrapper, .nested-form-table-wrapper",
    function (e) {
      e.stopPropagation();
      replaceAccordionTitle($(this));
      updateSerialNumbers($(this));
      intlTelInputInitialization();
    },
  );

  $(document).on(
    "cm-nested-forms:removed",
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
    'input[data-cm-id="cm_serial_no"]',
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
    success: function (response) {
      const modal = bootstrap.Dialog.getInstance(form.closest(".dialog")[0]);
      modal.hide();
      toastMessage(response?.message, "success");
      setTimeout(() => {
        window.location.reload();
      }, 1000);
    },
    error: function (error) {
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
      initialCountry: initialCountry,
      separateDialCode: [true, "true"].includes(separateDialCode),
      onlyCountries: onlyCountries,
      excludeCountries: excludeCountries,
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
