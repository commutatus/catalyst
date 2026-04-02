let hasUnsavedChanges = false;

function buildE164Number(iti, nationalNumber) {
  const countryData = iti.getSelectedCountryData();
  const dialCode = countryData.dialCode;
  // Remove all non-digit characters from national number
  const cleanNational = nationalNumber.replace(/\D/g, "").replace(/^0+/, "");
  return `+${dialCode}${cleanNational}`;
}

export function validateForm(form) {
  let submit = [];
  const phoneInputs = document.querySelectorAll('input[type="tel"]');
  phoneInputs.forEach((phoneInput) => {
    const iti = phoneInput.itiInstance;
    if (!iti) return;

    const nationalNumber = phoneInput?.value?.trim?.();

    // Get unformatted E.164 format (digits only with + prefix)
    // This removes all formatting like spaces, parentheses, dashes
    let unformattedNumber;

    if (nationalNumber) {
      // Try to get E.164 format if utils available
      try {
        if (window.intlTelInputUtils) {
          // E.164 format: +[country code][number] with no spaces or formatting
          unformattedNumber = iti.getNumber(
            window.intlTelInputUtils.numberFormat.E164
          );
        } else {
          // Manual fallback: get country data and build E.164 format
          unformattedNumber = buildE164Number(iti, nationalNumber);
        }
      } catch (e) {
        // Fallback to manual formatting
        unformattedNumber = buildE164Number(iti, nationalNumber);
      }
    } else {
      unformattedNumber = "";
    }

    const inputName =
      phoneInput.getAttribute("name") ||
      phoneInput.getAttribute("data-original-name");

    // Find or create hidden input to store the unformatted phone number
    let hiddenInput = phoneInput.parentElement.querySelector(
      `input[name="${inputName}"][type="hidden"]`
    );

    if (!hiddenInput) {
      hiddenInput = document.createElement("input");
      hiddenInput.type = "hidden";
      hiddenInput.name = inputName;
      phoneInput.parentElement.appendChild(hiddenInput);

      // Remove name from visible input to prevent duplicate submission
      phoneInput.removeAttribute("name");
      phoneInput.setAttribute("data-original-name", inputName);
    }

    // Store unformatted E.164 number (e.g., +14155552671)
    hiddenInput.value = unformattedNumber;
  });

  if (!form) return submit;

  form.find("input.required, textarea.required").each(function () {
    $(this).removeClass("is-invalid");
    if ($(this).hasClass("flatpickr-input")) {
      $(this).next("input").removeClass("is-invalid");
    }
    let isValueNull = $(this).val().trim().length === 0;
    if (isValueNull && $(this).attr("type") === "file") {
      isValueNull =
        $(`[data-attachment-name="${$(this).attr("id")}_attachments"]`).not(
          ".hidden"
        ).length === 0;
    }
    if (isValueNull) {
      if ($(this).hasClass("flatpickr-input")) {
        $(this).next("input").addClass("is-invalid");
      }
      $(this).addClass("is-invalid");
      $(this)[0].scrollIntoView(true);
      submit.push(true);
    }
  });

  form.find("select.required").each(function () {
    $(this).removeClass("is-invalid");
    let selected_value = $(this).val();
    if (!Array.isArray(selected_value)) {
      selected_value = selected_value.trim();
    }
    if (selected_value.length === 0) {
      $(this)
        .siblings(".ts-wrapper")
        .find(".ts-control")
        .addClass("is-invalid");
      $(this)[0].scrollIntoView(true);
      submit.push(true);
    }
  });

  $(".nested_input_validation").each(function () {
    var class_name;
    class_name = $(this).data("class-name");
    $(this)
      .parents(":nth(1)")
      .find("." + class_name)
      .addClass("hidden");
    if ($(this).val().trim().length === 0) {
      $(this)
        .parents(":nth(1)")
        .find("." + class_name)
        .removeClass("hidden");
      $(this)[0].scrollIntoView(true);
      submit.push(true);
    }
  });

  return submit;
}

$(document).on("click", '[data-behaviour="form_submit"]', function (e) {
  e.preventDefault();
  const commitAction = $(this).data("commit-action");
  const form = $(this).closest("form");

  if (form.length && commitAction) {
    // Set the hidden field value
    const commitActionField = form.find("#commit_action_field");
    if (commitActionField.length) {
      commitActionField.val(commitAction);
      $(".dropdown-toggle-split").addClass("visually-hidden");
    } else {
      // If hidden field doesn't exist, create it
      form.append(
        `<input type="hidden" name="commit_action" value="${commitAction}" />`
      );
    }
  }

  let form_class = $(this).data("form-class");
  let submit = validateForm(form);

  if (submit.length === 0) {
    const commitAction = $(this).data("commit-action");
    if (commitAction === "save_and_continue") {
      e.preventDefault();
      $('[data-behaviour="form_submit_spinner"]').removeClass(
        "visually-hidden"
      );
      $('[data-behaviour="form_submit"]').addClass("visually-hidden");
      $(".dropdown-toggle-split").addClass("visually-hidden");

      const hasLexxyEditor = $("lexxy-editor").length > 0;
      if (hasLexxyEditor) {
        $("lexxy-editor").each(function () {
          const content = $(this).val();
          const name = $(this).attr("name");
          if (name && content) {
            const escapedContent = content.replace(/"/g, '&quot;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
            const escapedName = name.replace(/"/g, '&quot;');
            form.append(
              `<input type="hidden" name="${escapedName}" value="${escapedContent}" />`
            );
          }
        });
        
        // Handle Action Text attachments for lexxy editors
        $("lexxy-editor").each(function () {
          const editorId = $(this).attr('id');
          if (editorId) {
            $(`input[name^="${editorId}_attachments_"]`).each(function () {
              const attachmentName = $(this).attr('name');
              const attachmentValue = $(this).val();
              if (attachmentName && attachmentValue) {
                const escapedName = attachmentName.replace(/"/g, '&quot;');
                const escapedValue = attachmentValue.replace(/"/g, '&quot;');
                form.append(`<input type="hidden" name="${escapedName}" value="${escapedValue}" />`);
              }
            });
          }
        });
      }

      // Check if form has file uploads and use FormData if needed
      const isMultipart = form.attr("enctype") === "multipart/form-data" || hasLexxyEditor;
      const ajaxOptions = {
        url: form.attr("action") + ".json",
        method: form.attr("method"),
        success: function (response) {
          $('[data-behaviour="form_submit_spinner"]').addClass(
            "visually-hidden"
          );
          $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
          $(".dropdown-toggle-split").removeClass("visually-hidden");
          const successMessage =
            response.message || "Form was successfully saved";
          toastMessage(successMessage, "success");
          if (response.data) {
            Object.keys(response.data).forEach((key) => {
              const field = form.find(`[name="${key}"]`);
              if (field.length) {
                field.val(response.data[key]);
              }
            });
          }

          hasUnsavedChanges = false;
        },
        error: function (error) {
          $('[data-behaviour="form_submit_spinner"]').addClass(
            "visually-hidden"
          );
          $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
          $(".dropdown-toggle-split").removeClass("visually-hidden");
          const errorMessage =
            error.responseJSON?.message || "Error saving form";
          toastMessage(errorMessage, "error");
        }
      };

      if (isMultipart) {
        ajaxOptions.data = new FormData(form[0]);
        ajaxOptions.contentType = false;
        ajaxOptions.processData = false;
      } else {
        ajaxOptions.data = form.serialize();
      }

      $.ajax(ajaxOptions);
      $(".dropdown-toggle.dropdown-toggle-split.show").removeClass("show");
      $(".dropdown-menu.table-action-dropdown.show").removeClass("show");
    } else {
      $("." + form_class).submit();
      hasUnsavedChanges = false;
      var dropdownElement = document.querySelector(
        '[data-bs-toggle="dropdown"]'
      );
      var dropdown = bootstrap.Dropdown.getInstance(dropdownElement);
      if (dropdown) {
        dropdown.hide();
      }
      if ($("." + form_class).attr("data-is-drawer-form") === "true") return;
      $('[data-behaviour="form_submit_spinner"]').removeClass(
        "visually-hidden"
      );
      return $('[data-behaviour="form_submit"]').addClass("visually-hidden");
    }
  } else {
    $(".dropdown-toggle-split").removeClass("visually-hidden");
  }
});

$(document).on("click", '[data-behaviour="discard_form"]', function (e) {
  e.preventDefault();
  const form = $(this).closest("form");
  if (hasUnsavedChanges) {
    let confirmLeave = confirm(
      "You have unsaved changes. Are you sure you want to discard them?"
    );
    if (!confirmLeave) {
      return;
    }
  }
  form[0].reset();
  hasUnsavedChanges = false;
  window.history.back();
});

$(document).on("turbo:submit-end", function (e) {
  $('[data-behaviour="form_submit_spinner"]').addClass("visually-hidden");
  return $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
});

window.addEventListener("pageshow", function (event) {
  if (event.persisted) {
    $('[data-behaviour="form_submit_spinner"]').addClass("visually-hidden");
    $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
    $(".dropdown-toggle-split").removeClass("visually-hidden");
    $('input[type="submit"]').prop("disabled", false);
  }
});

$(document).on("input", "input, textarea, select", function () {
  hasUnsavedChanges = true;
});

$(document).on("turbo:load", function () {
  window.onbeforeunload = null;
  if ($(document).find(".form-page").length > 0) {
    window.onbeforeunload = function (e) {
      if (hasUnsavedChanges) {
        const confirmationMessage =
          "You have unsaved changes. Are you sure you want to leave this page?";
        (e || window.event).returnValue = confirmationMessage; // Gecko + IE
        return confirmationMessage; // Webkit, Safari, Chrome etc.
      }
    };
  }
});

document.addEventListener("turbo:before-visit", function (event) {
  if ($(document).find(".form-page").length > 0) {
    if (!hasUnsavedChanges) return;

    const confirmLeave = confirm(
      "You have unsaved changes. Are you sure you want to leave this page?"
    );

    if (!confirmLeave) {
      event.preventDefault();
    }

    hasUnsavedChanges = false;
  }
});
