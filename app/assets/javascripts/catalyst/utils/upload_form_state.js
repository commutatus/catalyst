import { markAllFormsSaved } from "catalyst/controllers/unsaved_changes_controller";

// Tracks in-flight direct uploads per form so the rest of the UI can react:
// - Submit/CTA buttons are disabled while any file is still uploading, so a
//   form can't be submitted before all signed_ids are staged.
// - A submit that arrives anyway (e.g. pressing Enter) is deferred until the
//   pending uploads settle, then re-dispatched. Inputs stay fully usable
//   while uploads run.
// - Leaving the page (refresh, tab close, Turbo visit) while uploads run asks
//   for confirmation, as the progress would be lost.

export const UPLOAD_SUBMIT_BUTTON_SELECTOR =
  '[data-behaviour="form_submit"], .menu-toggle-split, [type="submit"]:not([data-behaviour="discard_form"])';

// Custom action dialogs render their submit button in the dialog footer,
// outside the form.
const MODAL_SUBMIT_BUTTON_SELECTOR =
  '.dialog-footer [data-controller~="custom-form-submit"]';

const pendingUploads = new WeakMap(); // form -> Set of tokens
const uploadingForms = new Set();

let guardsBound = false;

export const hasPendingUploads = (form) => {
  const tokens = form ? pendingUploads.get(form) : null;
  return !!tokens && tokens.size > 0;
};

const hasAnyPendingUploads = () =>
  Array.from(uploadingForms).some((form) => form.isConnected);

export const UPLOAD_LEAVE_CONFIRMATION =
  "Files are still uploading. The upload progress will be lost. Do you want to continue?";

// Registers one in-flight upload against the closest form. Returns a `done`
// callback that must be called exactly once when that upload settles (success,
// failure or abort). The token guard makes repeated calls a no-op.
export const trackPendingUpload = (form) => {
  if (!form) return () => {};

  let tokens = pendingUploads.get(form);
  if (!tokens) {
    tokens = new Set();
    pendingUploads.set(form, tokens);
    setUploadingState(form, true);
  }
  const token = {};
  tokens.add(token);

  bindGuardsOnce();

  return () => {
    if (!tokens.has(token)) return;
    tokens.delete(token);
    if (tokens.size === 0) {
      pendingUploads.delete(form);
      setUploadingState(form, false);
    }
  };
};

export const UPLOAD_IN_PROGRESS_TOOLTIP =
  "Files are still uploading. Please wait to submit.";

// Disabled buttons get `pointer-events: none` and fire no mouse events, so the
// tooltip is attached to the wrapper around them instead of the buttons.
const toggleUploadTooltip = (wrapper, uploading) => {
  const Tooltip = window.bootstrap?.Tooltip;
  if (uploading) {
    if (Tooltip) {
      Tooltip.getOrCreateInstance(wrapper, {
        title: UPLOAD_IN_PROGRESS_TOOLTIP,
        placement: "top",
        offset: [0, 6],
      });
    } else {
      wrapper.title = UPLOAD_IN_PROGRESS_TOOLTIP;
    }
    return;
  }
  Tooltip?.getInstance(wrapper)?.dispose();
  wrapper.removeAttribute("title");
};

const uploadSubmitButtons = (form) => {
  const buttons = Array.from(
    form.querySelectorAll(UPLOAD_SUBMIT_BUTTON_SELECTOR),
  );
  const dialog = form.closest(".dialog");
  if (dialog)
    buttons.push(...dialog.querySelectorAll(MODAL_SUBMIT_BUTTON_SELECTOR));
  return buttons;
};

const setUploadingState = (form, uploading) => {
  form.dataset.uploading = uploading ? "true" : "false";
  if (uploading) uploadingForms.add(form);
  else uploadingForms.delete(form);

  const wrappers = new Set();
  uploadSubmitButtons(form).forEach((button) => {
    button.disabled = uploading;
    const wrapper = button.closest(".btn-group") || button.parentElement;
    if (wrapper) wrappers.add(wrapper);
  });
  wrappers.forEach((wrapper) => toggleUploadTooltip(wrapper, uploading));
  if (!uploading && form.dataset.waitingSubmit === "true") {
    delete form.dataset.waitingSubmit;
    form.requestSubmit();
  }
};

const bindGuardsOnce = () => {
  if (guardsBound) return;
  guardsBound = true;

  window.addEventListener("beforeunload", (event) => {
    if (!hasAnyPendingUploads()) return;
    event.preventDefault();
    event.returnValue = "";
  });

  // Capture phase so this runs before the unsaved-changes guard; once the
  // user agrees to drop the uploads there is no point asking again.
  document.addEventListener(
    "turbo:before-visit",
    (event) => {
      if (!hasAnyPendingUploads()) return;
      if (confirm(UPLOAD_LEAVE_CONFIRMATION)) {
        markAllFormsSaved();
        return;
      }
      event.preventDefault();
      event.stopImmediatePropagation();
    },
    true,
  );

  document.addEventListener(
    "submit",
    (event) => {
      const form = event.target?.closest?.("form");
      if (!form || !hasPendingUploads(form)) return;
      event.preventDefault();
      event.stopImmediatePropagation();
      form.dataset.waitingSubmit = "true";
    },
    true,
  );
};
