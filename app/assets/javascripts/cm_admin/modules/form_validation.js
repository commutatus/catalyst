let hasUnsavedChanges = false;

export function validateForm(form) {
  let submit = [];
  const phoneInputs = document.querySelectorAll('input[type="tel"]');
  phoneInputs.forEach((phoneInput) => {
    const iti = phoneInput.itiInstance;
    if (!iti) return;
    
    // Get the country data
    const countryData = iti.getSelectedCountryData();
    const dialCode = countryData.dialCode;
    const nationalNumber = phoneInput?.value?.trim?.();
    
    // Build formatted international number manually
    // Format: +{dialCode} {nationalNumber}
    let formattedNumber;
    
    if (nationalNumber) {
      // Remove any leading zeros or spaces from national number
      const cleanNational = nationalNumber.replace(/^0+/, '').trim();
      
      // Try to get formatted version if utils available
      try {
        if (window.intlTelInputUtils) {
          formattedNumber = iti.getNumber(window.intlTelInputUtils.numberFormat.INTERNATIONAL);
        } else {
          // Manual formatting: +dialCode nationalNumber
          formattedNumber = formatPhoneWithDial(dialCode, cleanNational);
        }
      } catch (e) {
        // Fallback to manual formatting
        formattedNumber = formatPhoneWithDial(dialCode, cleanNational);
      }
    } else {
      formattedNumber = '';
    }
    
    const inputName = phoneInput.getAttribute('name') || phoneInput.getAttribute('data-original-name');
    
    // Find or create hidden input to store the phone number with dial code
    let hiddenInput = phoneInput.parentElement.querySelector(`input[name="${inputName}"][type="hidden"]`);
    
    if (!hiddenInput) {
      hiddenInput = document.createElement('input');
      hiddenInput.type = 'hidden';
      hiddenInput.name = inputName;
      phoneInput.parentElement.appendChild(hiddenInput);
      
      // Remove name from visible input to prevent duplicate submission
      phoneInput.removeAttribute('name');
      phoneInput.setAttribute('data-original-name', inputName);
    }
    
    // Store formatted international number with dial code
    hiddenInput.value = formattedNumber;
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
      $(this).parent().find("select").addClass("is-invalid");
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

function formatPhoneWithDial(dialCode, phone_number) {
  return `+${dialCode} ${phone_number}`;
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

      // Check if form has file uploads and use FormData if needed
      const isMultipart = form.attr("enctype") === "multipart/form-data";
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
  form[0].reset();
  hasUnsavedChanges = false;
  window.history.back();
});

$(document).on("turbo:submit-end", function (e) {
  $('[data-behaviour="form_submit_spinner"]').addClass("visually-hidden");
  return $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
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
