let hasUnsavedChanges = false;

// Helper function to filter active lexxy editors (not destroyed or hidden)
function filterActiveLexxyEditors($editor) {
  const $nestedField = $editor.closest(".nested-fields");
  if ($nestedField.length > 0) {
    const destroyField = $nestedField.find(".destroy-field");
    if (destroyField.length > 0 && destroyField.val() === "1") {
      return false;
    }
    if ($nestedField.is(":hidden")) {
      return false;
    }
  }
  return true;
}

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
            window.intlTelInputUtils.numberFormat.E164,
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
      `input[name="${inputName}"][type="hidden"]`,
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

  form
    .find("input.required, textarea.required")
    .filter(function () {
      if ($(this).hasClass("flatpickr-input")) {
        return $(this).parents(".hidden").length === 0;
      }
      if ($(this).attr("type") === "file") {
        return $(this).parents(".hidden").length === 0;
      }
      return $(this).is(":visible");
    })
    .each(function () {
      $(this).removeClass("is-invalid");
      if ($(this).hasClass("flatpickr-input")) {
        $(this).next("input").removeClass("is-invalid");
      }
      const isFileInput = $(this).attr("type") === "file";
      const fileUploadLabel = isFileInput
        ? $(this)
            .closest('[data-field-type$="file_upload"]')
            .find(".cm-file-upload-label")
        : $();
      if (isFileInput) {
        fileUploadLabel.removeClass("is-invalid");
      }
      let isValueNull = $(this).val().trim().length === 0;
      if (isValueNull && isFileInput) {
        isValueNull =
          $(`[data-attachment-name="${$(this).attr("id")}_attachments"]`).not(
            ".hidden",
          ).length === 0;
      }
      if (isValueNull) {
        if ($(this).hasClass("flatpickr-input")) {
          $(this).next("input").addClass("is-invalid");
        }
        $(this).addClass("is-invalid");
        if (isFileInput && fileUploadLabel.length) {
          fileUploadLabel.addClass("is-invalid");
          fileUploadLabel[0].scrollIntoView({
            behavior: "smooth",
            block: "center",
          });
        } else {
          $(this)[0].scrollIntoView(true);
        }
        submit.push(true);
      }
    });

  form
    .find("select.required")
    .filter(function () {
      return $(this).parents(".hidden").length === 0;
    })
    .each(function () {
      $(this).removeClass("is-invalid");
      $(this)
        .siblings(".ts-wrapper")
        .find(".ts-control")
        .removeClass("is-invalid");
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
        `<input type="hidden" name="commit_action" value="${commitAction}" />`,
      );
    }
  }

  let form_class = $(this).data("form-class");
  let submit = validateForm(form);

  if (submit.length === 0) {
    form.find('[data-converted-time="true"]').each(function () {
      const utcValue = $(this).attr("data-utc-value");
      if (utcValue) $(this).val(utcValue);
    });

    const commitAction = $(this).data("commit-action");
    if (commitAction === "save_and_continue") {
      e.preventDefault();
      $('[data-behaviour="form_submit_spinner"]').removeClass(
        "visually-hidden",
      );
      $('[data-behaviour="form_submit"]').addClass("visually-hidden");
      $(".dropdown-toggle-split").addClass("visually-hidden");

      // Store lexxy editor data to add to FormData later
      const lexxyEditorData = [];
      const hasLexxyEditor = $("lexxy-editor").length > 0;

      if (hasLexxyEditor) {
        // Process lexxy editor content with individual error handling
        $("lexxy-editor")
          .not("template lexxy-editor")
          .each(function () {
            try {
              // Check if this editor should be processed
              if (!filterActiveLexxyEditors($(this))) {
                return; // Skip this editor
              }

              const content = $(this).val();
              const name = $(this).attr("name");
              if (name && content) {
                lexxyEditorData.push({ name: name, value: content });
              }
            } catch (error) {
              console.error("Error processing individual lexxy editor:", error);
              // Continue with other editors even if this one fails
            }
          });

        // Handle Action Text attachments for lexxy editors (exclude templates and destroyed fields)
        $("lexxy-editor")
          .not("template lexxy-editor")
          .each(function () {
            try {
              // Check if this editor should be processed
              if (!filterActiveLexxyEditors($(this))) {
                return; // Skip this editor
              }

              const editorId = $(this).attr("id");
              if (editorId) {
                $(`input[name^="${editorId}_attachments_"]`).each(function () {
                  try {
                    const attachmentName = $(this).attr("name");
                    const attachmentValue = $(this).val();
                    if (attachmentName && attachmentValue) {
                      lexxyEditorData.push({
                        name: attachmentName,
                        value: attachmentValue,
                      });
                    }
                  } catch (attachmentError) {
                    console.error(
                      "Error processing lexxy attachment:",
                      attachmentError,
                    );
                  }
                });
              }
            } catch (error) {
              console.error(
                "Error processing lexxy attachments for editor:",
                error,
              );
            }
          });
      }

      // Check if form has file uploads and use FormData if needed
      const isMultipart =
        form.attr("enctype") === "multipart/form-data" || hasLexxyEditor;
      const ajaxOptions = {
        url: form.attr("action") + ".json",
        method: form.attr("method"),
        success: function (response) {
          $('[data-behaviour="form_submit_spinner"]').addClass(
            "visually-hidden",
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

          if (response.reload_url) {
            $.ajax({
              url: response.reload_url,
              method: "GET",
              success: function (html) {
                const $newContent = $(html);
                $(".nested-field-wrapper").each(function () {
                  const tableName = $(this).data("table-name");
                  const $newWrapper = $newContent.find(
                    `[data-table-name="${tableName}"]`,
                  );
                  if ($newWrapper.length) {
                    const scrollTop = $(window).scrollTop();
                    const destroyedRecords = [];
                    $(this)
                      .find(".destroy-field")
                      .each(function () {
                        if (this.value === "1") {
                          const recordId = $(this)
                            .closest(".nested-fields")
                            .find('input[name*="[id]"]')
                            .val();
                          destroyedRecords.push(recordId);
                        }
                      });
                    $(this).replaceWith($newWrapper);
                    if (destroyedRecords.length > 0) {
                      $newWrapper.find(".nested-fields").each(function () {
                        const idField = $(this).find('input[name*="[id]"]');
                        if (
                          idField.length &&
                          destroyedRecords.includes(idField.val())
                        ) {
                          const destroyField = $(this).find(".destroy-field");
                          destroyField.val("1");
                          $(this).hide(); // Hide the destroyed record
                        }
                      });
                    }
                    $(window).scrollTop(scrollTop);
                    if (window.Stimulus && window.Stimulus.application) {
                      window.Stimulus.application.load();
                    }
                    if (window.cmSelect) {
                      $newWrapper
                        .find(
                          'select.tom-select, select[data-controller="select"]',
                        )
                        .each(function () {
                          window.cmSelect(this);
                        });
                    }
                  }
                });
              },
              error: function (xhr, status, error) {
                console.error("Error reloading form:", error);
                toastMessage(
                  "Error reloading form content. Please refresh the page.",
                  "error",
                );
              },
            });
          }

          hasUnsavedChanges = false;
        },
        error: function (error) {
          $('[data-behaviour="form_submit_spinner"]').addClass(
            "visually-hidden",
          );
          $('[data-behaviour="form_submit"]').removeClass("visually-hidden");
          $(".dropdown-toggle-split").removeClass("visually-hidden");
          const errorMessage =
            error.responseJSON?.message || "Error saving form";
          toastMessage(errorMessage, "error");
          window.scrollTo({ top: 0, behavior: "smooth" });
        },
      };

      if (isMultipart) {
        const formData = new FormData();
        form
          .find("input, select, textarea")
          .not("template input, template select, template textarea")
          .each(function () {
            const $input = $(this);
            const name = $input.attr("name");

            if (!name) return;

            if ($input.attr("type") === "file") {
              const files = this.files;
              if (files && files.length > 0) {
                for (let i = 0; i < files.length; i++) {
                  formData.append(name, files[i]);
                }
              }
            } else if (
              $input.attr("type") === "checkbox" ||
              $input.attr("type") === "radio"
            ) {
              if ($input.is(":checked")) {
                formData.append(name, $input.val());
              }
            } else {
              formData.append(name, $input.val());
            }
          });
        lexxyEditorData.forEach(function (item) {
          formData.append(item.name, item.value);
        });
        ajaxOptions.data = formData;
        ajaxOptions.contentType = false;
        ajaxOptions.processData = false;
      } else {
        // Serialize only non-template inputs
        let serializedData = form
          .find("input, select, textarea")
          .not("template input, template select, template textarea")
          .serialize();
        lexxyEditorData.forEach(function (item) {
          const encodedName = encodeURIComponent(item.name);
          const encodedValue = encodeURIComponent(item.value);
          serializedData +=
            (serializedData ? "&" : "") + encodedName + "=" + encodedValue;
        });

        ajaxOptions.data = serializedData;
      }

      $.ajax(ajaxOptions);
      $(".dropdown-toggle.dropdown-toggle-split.show").removeClass("show");
      $(".dropdown-menu.table-action-dropdown.show").removeClass("show");
    } else {
      $("." + form_class).submit();
      hasUnsavedChanges = false;
      var dropdownElement = document.querySelector(
        '[data-bs-toggle="dropdown"]',
      );
      var dropdown = bootstrap.Dropdown.getInstance(dropdownElement);
      if (dropdown) {
        dropdown.hide();
      }
      if ($("." + form_class).attr("data-is-drawer-form") === "true") return;
      $('[data-behaviour="form_submit_spinner"]').removeClass(
        "visually-hidden",
      );
      return $('[data-behaviour="form_submit"]').addClass("visually-hidden");
    }
  } else {
    $(".dropdown-toggle-split").removeClass("visually-hidden");
    window.scrollTo({ top: 0, behavior: "smooth" });
  }
});

$(document).on("click", '[data-behaviour="discard_form"]', function (e) {
  e.preventDefault();
  if (hasUnsavedChanges) {
    let confirmLeave = confirm(
      "You have unsaved changes. Are you sure you want to discard them?",
    );
    if (!confirmLeave) {
      return;
    }
  }
  const form = $(this).closest("form");
  const referrerField = form.find('input[name="referrer"]');
  const referrerUrl = referrerField.length ? referrerField.val() : null;
  const defaultRedirect = window.cmAdminConfig?.defaultRedirectPath;
  const modelName = $(this).data("model-name");
  const actionName = $(this).data("action-name");
  const recordId = $(this).data("record-id");
  form[0].reset();
  hasUnsavedChanges = false;

  function navigateAfterDiscard() {
    if (referrerUrl) {
      Turbo.visit(referrerUrl);
    } else {
      if (defaultRedirect) {
        const onFetchResponse = (event) => {
          if (event.detail.fetchResponse.statusCode >= 500) {
            event.preventDefault();
            Turbo.visit(defaultRedirect);
          }
        };
        document.addEventListener(
          "turbo:before-fetch-response",
          onFetchResponse,
          { once: true },
        );
      }
      window.history.back();
    }
  }

  if (modelName && actionName) {
    const csrfToken = document.querySelector(
      'meta[name="csrf-token"]',
    )?.content;
    $.ajax({
      url: "/cm_admin/cm_api/clear_progressive_form",
      method: "DELETE",
      headers: { "X-CSRF-Token": csrfToken },
      data: {
        model_name: modelName,
        action_name: actionName,
        record_id: recordId,
      },
    }).always(navigateAfterDiscard);
  } else {
    navigateAfterDiscard();
  }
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
      "You have unsaved changes. Are you sure you want to leave this page?",
    );

    if (!confirmLeave) {
      event.preventDefault();
    }

    hasUnsavedChanges = false;
  }
});
