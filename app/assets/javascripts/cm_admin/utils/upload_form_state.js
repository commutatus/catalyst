// Tracks in-flight direct uploads per form so the rest of the UI can react:
// - Submit/CTA buttons are disabled while any file is still uploading, so a
//   form can't be submitted before all signed_ids are staged.
// - A submit that arrives anyway (e.g. pressing Enter) is deferred until the
//   pending uploads settle, then re-dispatched. Inputs stay fully usable
//   while uploads run.

export const UPLOAD_SUBMIT_BUTTON_SELECTOR =
  '[data-behaviour="form_submit"], .dropdown-toggle-split, [type="submit"]:not([data-behaviour="discard_form"])';

const pendingUploads = new WeakMap(); // form -> Set of tokens

let submitGuardBound = false;

export const hasPendingUploads = (form) => {
  const tokens = form ? pendingUploads.get(form) : null;
  return !!tokens && tokens.size > 0;
};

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

  bindSubmitGuardOnce();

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

const setUploadingState = (form, uploading) => {
  form.dataset.uploading = uploading ? "true" : "false";
  const wrappers = new Set();
  form.querySelectorAll(UPLOAD_SUBMIT_BUTTON_SELECTOR).forEach((button) => {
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

const bindSubmitGuardOnce = () => {
  if (submitGuardBound) return;
  submitGuardBound = true;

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
