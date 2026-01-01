import jQuery from "jquery";
window.jQuery = jQuery; // <- "select2" will check this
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
import Select2 from "select2";
import LocalTime from "local-time";
Select2();

// import '@nathanvda/cocoon'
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
  $(".select-2").each(function () {
    $(this).select2({
      theme: "bootstrap-5",
      closeOnSelect: !$(this).prop("multiple")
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
          img.attr("src", "/assets/preview_unavailable.png");
        }
        $(upload_div)
          .find('[data-section="image-preview"]')
          .find('[data-section="destroy-attachment"]')
          .prepend(img);
      } else {
        // For non-image files, show default upload icon
        var img = $('<img height="50" width="50" class="rounded"/>');
        img.attr("src", "/assets/preview_unavailable.png");
        $(upload_div)
          .find('[data-section="image-preview"]')
          .find('[data-section="destroy-attachment"]')
          .prepend(img);
      }
    }
  }
);

// Drag and drop functionality for single file upload
$(document).on(
  "dragover",
  '[data-field-type="single_file_upload"]',
  function (e) {
    e.preventDefault();
    e.stopPropagation();
    $(this).find(".cm-file-upload-label").addClass("drag-over");
  }
);

$(document).on(
  "dragenter",
  '[data-field-type="single_file_upload"]',
  function (e) {
    e.preventDefault();
    e.stopPropagation();
    $(this).find(".cm-file-upload-label").addClass("drag-over");
  }
);

$(document).on(
  "dragleave",
  '[data-field-type="single_file_upload"]',
  function (e) {
    e.preventDefault();
    e.stopPropagation();
    const relatedTarget =
      e.relatedTarget || document.elementFromPoint(e.clientX, e.clientY);
    const $this = $(this);
    if (
      !relatedTarget ||
      (!$this.is(relatedTarget) && !$this[0].contains(relatedTarget))
    ) {
      $this.find(".cm-file-upload-label").removeClass("drag-over");
    }
  }
);

$(document).on("drop", '[data-field-type="single_file_upload"]', function (e) {
  e.preventDefault();
  e.stopPropagation();
  $(this).find(".cm-file-upload-label").removeClass("drag-over");

  const files = e.originalEvent.dataTransfer.files;
  if (files && files.length > 0) {
    const file = files[0];
    const upload_div = $(this);
    const fileInput = upload_div.find("input[type='file']")[0];

    if (fileInput) {
      // Create a new FileList-like object and assign to input
      const dataTransfer = new DataTransfer();
      dataTransfer.items.add(file);
      fileInput.files = dataTransfer.files;

      // Trigger change event to use existing processing logic
      $(fileInput).trigger("change");
    }
  }
});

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
        $(upload_div).find('[data-section="image-preview"]')
          .append(`<div data-section="destroy-attachment" data-index="${index}" data-attachment-name="${element_id}_attachments">\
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

// Drag and drop functionality for multi file upload
$(document).on(
  "dragover dragenter",
  '[data-field-type="multi_file_upload"]',
  function (e) {
    e.preventDefault();
    e.stopPropagation();
    $(this).find(".cm-file-upload-label")?.addClass("drag-over");
  }
);

$(document).on(
  "dragleave",
  '[data-field-type="multi_file_upload"]',
  function (e) {
    e.preventDefault();
    e.stopPropagation();
    const relatedTarget =
      e.relatedTarget || document.elementFromPoint(e.clientX, e.clientY);
    const $this = $(this);
    const isDraggedOutside =
      !relatedTarget ||
      (!$this.is(relatedTarget) && !$this[0].contains(relatedTarget));
    if (isDraggedOutside) {
      $this.find(".cm-file-upload-label")?.removeClass("drag-over");
    }
  }
);

$(document).on("drop", '[data-field-type="multi_file_upload"]', function (e) {
  e.preventDefault();
  e.stopPropagation();
  $(this).find(".cm-file-upload-label")?.removeClass("drag-over");

  const files = e.originalEvent.dataTransfer.files;
  if (files && files.length > 0) {
    const upload_div = $(this);
    const fileInput = upload_div.find("input[type='file']")[0];

    if (fileInput) {
      // Create a new FileList-like object and assign to input
      const dataTransfer = new DataTransfer();
      for (let i = 0; i < files.length; i++) {
        dataTransfer.items.add(files[i]);
      }
      fileInput.files = dataTransfer.files;

      // Trigger change event to use existing processing logic
      $(fileInput).trigger("change");
    }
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
            results: data.results
          };
        }
      },
      minimumInputLength: 0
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