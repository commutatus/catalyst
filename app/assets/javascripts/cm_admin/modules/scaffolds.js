import jQuery from "jquery";
window.jQuery = jQuery; // <- "select2" will check this
window.$ = jQuery;

// This is a hack to fix 'process is not defined'
// Ref article: https://adambien.blog/roller/abien/entry/uncaught_referenceerror_process_is_not
// Based on this filter dropdown works.
window.process = {
  env: {
    NODE_ENV: "development",
  },
};

import "moment";
import "bootstrap";
import "@popperjs/core";
import "flatpickr";
import intlTelInput from "intl-tel-input";
import "trix";
import "@rails/actiontext";
import Select2 from "select2";
import LocalTime from "local-time";
Select2();

// import '@nathanvda/cocoon'
import "daterangepicker";

document.addEventListener("turbo:load", function () {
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
        },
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
        },
      });
    });
  flatpickr("[data-behaviour='filter'][data-filter-type='date']", {
    mode: "range",
  });
  $(".select-2").each(function () {
    $(this).select2({
      theme: "bootstrap-5",
      closeOnSelect: !$(this).prop("multiple"),
    });
  });

  LocalTime.start();

  setup_select_2_ajax();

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
        onUpdate: function (evt) {
          var itemEl = evt.item;
          $(itemEl)
            .parent('[data-section="nested-form-body"]')
            .find("[data-section='draggable']")
            .each(function (index, el) {
              $(el)
                .find(".hidden-position")
                .val(index + 1);
            });
          $('[data-cm-id="cm_serial_no"]').each((index, field) => {
            $(field).val(index + 1);
          });
        },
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
      },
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
  '[data-section="destroy-attachment"] button',
  function (e) {
    e.preventDefault();
    var ar_id = $(this)
      .parent('[data-section="destroy-attachment"]')
      .data("ar-id");
    $(this).parent('[data-section="destroy-attachment"]').addClass("hidden");
    $(this)
      .closest('[data-field-type="single_file_upload"]')
      .find("input")
      .val("");
    $(this)
      .closest('[data-field-type="single_file_upload"]')
      .find("label")
      .removeClass("hidden");
    $(this).append(
      '<input type="text" name="attachment_destroy_ids[]" value="' +
      ar_id +
      '"/>'
    );
  }
);

$(document).on(
  "change",
  '[data-field-type="single_file_upload"] input',
  function (e) {
    // blah.src = URL.createObjectURL(file)
    const [file] = $(this)[0].files;
    if (file) {
      const upload_div = $(this).closest(
        '[data-field-type="single_file_upload"]'
      );
      $(upload_div).find("input").addClass("hidden");
      $(upload_div).find("label").addClass("hidden");
      $(upload_div)
        .find('[data-section="destroy-attachment"]')
        .removeClass("hidden");
      // Truncate the file name in the format: file...me.png
      const fileName = file.name;
      const maxLength = 7;
      const extension = fileName.split(".").pop();
      const nameWithoutExtension = fileName.substring(
        0,
        fileName.lastIndexOf(".")
      );
      const truncatedName =
        nameWithoutExtension.length > maxLength
          ? `${nameWithoutExtension.substring(
            0,
            maxLength
          )}...${nameWithoutExtension.slice(-2)}.${extension}`
          : fileName;
      $(upload_div).find('[data-section="image-preview"]')
        .html(`<div data-section="destroy-attachment" data-attachment-name="listing[media_items_attributes][0]_attachment_attachments">\
        <span class="btn-link">${truncatedName}</span>\
        <button class="btn-ghost">\
          <i class="fa-regular fa-xmark"></i>\
        </button>\
      </div>`);
      var allowExtention = ".jpg,.bmp,.gif,.png";
      var extention = file.name
        .substring(file.name.lastIndexOf(".") + 1)
        .toLowerCase();
      if (allowExtention.indexOf(extention) > -1) {
        var img = $('<img height="50" width="50" class="rounded"/>');
        try {
          img.attr("src", URL.createObjectURL(file));
        } catch (error) {
          img.attr("src", "/assets/file_upload_default.png");
        }
        $(upload_div)
          .find('[data-section="image-preview"]')
          .find('[data-section="destroy-attachment"]')
          .prepend(img);
      } else {
        // For non-image files, show default upload icon
        var img = $('<img height="50" width="50" class="rounded"/>');
        img.attr("src", "/assets/file_upload_default.png");
        $(upload_div)
          .find('[data-section="image-preview"]')
          .find('[data-section="destroy-attachment"]')
          .prepend(img);
      }
    }
  }
);

$(document).on(
  "change",
  '[data-field-type="multi_file_upload"] input',
  function (e) {
    const files = $(this)[0].files;
    const element_id = $(this).attr("id");
    const upload_div = $(this).closest('[data-field-type="multi_file_upload"]');
    $(upload_div).find('[data-section="image-preview"]').html("");
    if (files) {
      $.each(files, function (index, file) {
        $(upload_div)
          .find('[data-section="destroy-attachment"]')
          .removeClass("hidden");
        $(upload_div).find(
          '[data-section="image-preview"]'
        ).append(`<div data-section="destroy-attachment" data-index="${index}" data-attachment-name="${element_id}_attachments">\
          <span class="btn-link">${file.name}</span>\
        </div>`);
        var allowExtention = ".jpg,.bmp,.gif,.png";
        var extention = file.name
          .substring(file.name.lastIndexOf(".") + 1)
          .toLowerCase();

        if (allowExtention.indexOf(extention) > -1) {
          var img = $('<img height="50" width="50" class="rounded"/>');
          img.attr("src", URL.createObjectURL(file));
          $(upload_div)
            .find('[data-section="image-preview"]')
            .find(`[data-index="${index}"]`)
            .prepend(img);
        }
      });
    }
  }
);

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

$(document).on(
  "change",
  '[data-behaviour="permission-toggle"]',
  function (e) {
    const isOn = this.checked;
    const targetName = this.id.replace('toggle-', '');
    const formInner = $(`[data-target="${targetName}"]`);

    if (formInner) {

      if (!isOn) {
        formInner.find('[data-behaviour="permission-check-all"]').prop('checked', false);
        formInner.find('[data-behaviour="permission-check-box"]').prop('checked', false);
        formInner.find(".cm-select-tag").addClass("hidden");
      }

      formInner.toggleClass('hidden');
    }
  }
);

$(document).on('input', '[data-behaviour="permission-search"]', function () {
  const searchText = this.value.toLowerCase();
  const wrapper = $('[data-section="permission-models-wrapper"]');
  const items = wrapper.find('[data-section="permission-model-item"]');

  items.each(function () {
    const nameDiv = $(this).find('[data-section="permission-model-name"]');
    const nameText = nameDiv.text().toLowerCase();

    if (nameText.includes(searchText) || searchText === '') {
      $(this).show();
    } else {
      $(this).hide();
    }
  });
});

window.addEventListener("popstate", (e) => window.location.reload());

function setup_select_2_ajax() {
  $(".select-2-ajax").each(function (index, element) {
    $(element).select2({
      theme: "bootstrap-5",
      closeOnSelect: !$(element).prop("multiple"),
      ajax: {
        url: $(element)[0]["dataset"].ajaxUrl,
        dataType: "json",
        processResults: (data, params) => {
          return {
            results: data.results,
          };
        },
      },
      minimumInputLength: 0,
    });
  });
}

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
        strategy: "fixed",
      }),
    });
  });
});

document.addEventListener("turbo:load", () => {
  const telInputs = document.querySelectorAll("[type=tel]");
  if (!telInputs) return;
  telInputs.forEach((input) => {
    intlTelInput(input, {
      formatAsYouType: false,
      formatOnDisplay: false,
      strictMode: true,
      validationNumberTypes: $(input).data("validation-number-types") || [
        "MOBILE",
      ],
      geoIpLookup: (callback) => {
        fetch("https://ipapi.co/json")
          .then((res) => res.json())
          .then((data) => callback(data.country_code))
          .catch(() => callback("us"));
      },
      loadUtils: () =>
        import(
          "https://cdn.jsdelivr.net/npm/intl-tel-input@25.3.1/build/js/utils.js"
        ),
      initialCountry: $(input).data("initial-country") || "auto",
      separateDialCode: $(input).data("separate-dial-code") || false,
      onlyCountries: $(input).data("only-countries") || [],
      excludeCountries: $(input).data("exclude-countries") || [],
    });
  });
});

document.addEventListener("turbo:load", () => {
  $(document).on("click", "[data-behaviour='kanban-view']", function () {
    const url = new URL(window.location.href);
    url.searchParams.delete("view_type");
    url.searchParams.delete("page");
    url.searchParams.set("view_type", "kanban");
    Turbo.visit(url.toString());
  });

  $(document).on("click", "[data-behaviour='table-view']", function () {
    const url = new URL(window.location.href);
    url.searchParams.delete("view_type");
    Turbo.visit(url.toString());
  });
});

// Auth Layout Toggle - Change this keyword to switch layouts
document.addEventListener("turbo:load", () => {
  const config = window.cmAuthConfig || {};
  const authWrapper = document.getElementById("authWrapper");
  if (!authWrapper) return;

  const isSplit = config.authLayout === "split_screen";
  const bgImage = config.authImageUrl ? `url(${config.authImageUrl})` : null;
  const authImageSide = authWrapper.querySelector(".auth-image-side");

  authWrapper.classList.toggle("split-screen-layout", isSplit);
  authWrapper.classList.toggle("background-image-layout", !isSplit);

  let existingStyle = document.getElementById('auth-wrapper-style');
  if (existingStyle) {
    existingStyle.remove();
  }

  if (bgImage) {
    authWrapper.style.backgroundImage = isSplit ? "" : bgImage;
    if (authImageSide) authImageSide.style.backgroundImage = isSplit ? bgImage : "";
  } else {
    document.head.appendChild(Object.assign(document.createElement('style'), {
      id: 'auth-wrapper-style',
      textContent: '.auth-wrapper.background-image-layout::before { display: none !important; }'
    }));
  }
});