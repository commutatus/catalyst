import { Controller } from "@hotwired/stimulus";

const initialStates = new WeakMap();
const trackedForms = new Set();
const navigationDecisions = new WeakMap();

function formKey(form) {
  return `${form.id}:${form.action}:${form.method}`;
}

function pendingSubmissionKey(form) {
  return `catalyst:unsaved-changes:${formKey(form)}`;
}

function readPendingSubmission(form) {
  try {
    return JSON.parse(sessionStorage.getItem(pendingSubmissionKey(form)));
  } catch (_) {
    return null;
  }
}

function writePendingSubmission(form) {
  try {
    sessionStorage.setItem(
      pendingSubmissionKey(form),
      JSON.stringify({ initialState: initialStates.get(form) }),
    );
  } catch (_) {}
}

function clearPendingSubmission(form) {
  try {
    sessionStorage.removeItem(pendingSubmissionKey(form));
  } catch (_) {}
}

function serializeFile(file) {
  if (file.name === "" && file.size === 0) return "";
  return `${file.name}:${file.size}:${file.lastModified}`;
}

function serializeTelInput(input) {
  const value = input.value.trim();
  if (!value) return "";

  const digits = value.replace(/\D/g, "");
  if (!digits) return "";
  if (value.startsWith("+")) return `+${digits}`;

  const dialCode = input.itiInstance?.getSelectedCountryData().dialCode;
  if (!dialCode) return digits;
  return `+${dialCode}${digits.replace(/^0+/, "")}`;
}

function telInputsByName(form) {
  const inputs = new Map();
  form.querySelectorAll('input[type="tel"]').forEach((input) => {
    if (!input.itiInstance) return;

    const name = input.name || input.dataset.originalName;
    if (name && !inputs.has(name)) inputs.set(name, input);
  });
  return inputs;
}

export function serializeForm(form) {
  const ignoredNames = new Set(["authenticity_token"]);
  form
    .querySelectorAll("[data-unsaved-changes-ignore][name]")
    .forEach((field) => ignoredNames.add(field.name));
  const telInputs = telInputsByName(form);
  return Array.from(new FormData(form).entries())
    .flatMap(([name, value]) => {
      if (ignoredNames.has(name)) return [];
      let serializedValue = value;
      if (telInputs.has(name)) {
        serializedValue = serializeTelInput(telInputs.get(name));
      } else if (value instanceof File) {
        serializedValue = serializeFile(value);
      }
      return [
        `${encodeURIComponent(name)}=${encodeURIComponent(serializedValue)}`,
      ];
    })
    .join("&");
}

export function markFormSaved(form) {
  if (!form) return;
  initialStates.set(form, serializeForm(form));
  clearPendingSubmission(form);
}

export function markAllFormsSaved() {
  trackedForms.forEach((form) => {
    if (form.isConnected) markFormSaved(form);
  });
}

export function formHasUnsavedChanges(form) {
  return (
    initialStates.has(form) && serializeForm(form) !== initialStates.get(form)
  );
}

export default class extends Controller {
  static values = {
    message: {
      type: String,
      default:
        "You have unsaved changes. Are you sure you want to leave this page?",
    },
  };

  connect() {
    this.submissionInProgress = false;
    this.userInteracted = false;

    const pendingSubmission = readPendingSubmission(this.element);
    if (
      typeof pendingSubmission?.initialState === "string" &&
      this.element.dataset.unsavedChangesValidationFailed === "true"
    ) {
      initialStates.set(this.element, pendingSubmission.initialState);
      clearPendingSubmission(this.element);
    } else {
      clearPendingSubmission(this.element);
      this.captureInitialState();
    }
    trackedForms.add(this.element);

    this.check = this.check.bind(this);
    this.onBeforeUnload = this.onBeforeUnload.bind(this);
    this.onPageShow = this.onPageShow.bind(this);
    this.onBeforeVisit = this.onBeforeVisit.bind(this);
    this.onSubmit = this.onSubmit.bind(this);
    this.onTurboSubmitEnd = this.onTurboSubmitEnd.bind(this);
    this.onReset = this.onReset.bind(this);
    this.onSubmissionStart = this.onSubmissionStart.bind(this);
    this.onSaved = this.onSaved.bind(this);

    window.addEventListener("beforeunload", this.onBeforeUnload);
    window.addEventListener("pageshow", this.onPageShow);
    document.addEventListener("turbo:before-visit", this.onBeforeVisit);
    document.addEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    this.element.addEventListener("input", this.check);
    this.element.addEventListener("change", this.check);
    this.element.addEventListener("submit", this.onSubmit);
    this.element.addEventListener("reset", this.onReset);
    this.element.addEventListener(
      "unsaved-changes:submission-start",
      this.onSubmissionStart,
    );
    this.element.addEventListener("unsaved-changes:saved", this.onSaved);
  }

  disconnect() {
    trackedForms.delete(this.element);
    initialStates.delete(this.element);
    window.removeEventListener("beforeunload", this.onBeforeUnload);
    window.removeEventListener("pageshow", this.onPageShow);
    document.removeEventListener("turbo:before-visit", this.onBeforeVisit);
    document.removeEventListener("turbo:submit-end", this.onTurboSubmitEnd);
    this.element.removeEventListener("input", this.check);
    this.element.removeEventListener("change", this.check);
    this.element.removeEventListener("submit", this.onSubmit);
    this.element.removeEventListener("reset", this.onReset);
    this.element.removeEventListener(
      "unsaved-changes:submission-start",
      this.onSubmissionStart,
    );
    this.element.removeEventListener("unsaved-changes:saved", this.onSaved);
  }

  captureInitialState() {
    initialStates.set(this.element, serializeForm(this.element));
    // Form enhancers normalize some values after connect, so capture them too.
    requestAnimationFrame(() => {
      requestAnimationFrame(() => {
        this.recaptureInitialState();
        this.element.querySelectorAll('input[type="tel"]').forEach((input) => {
          input.itiInstance?.promise?.then(
            () => this.recaptureInitialState(),
            () => this.recaptureInitialState(),
          );
        });
      });
    });
  }

  recaptureInitialState() {
    if (
      !this.element.isConnected ||
      this.submissionInProgress ||
      this.userInteracted ||
      this.element.contains(document.activeElement)
    ) {
      return;
    }
    initialStates.set(this.element, serializeForm(this.element));
  }

  check() {
    this.userInteracted = true;
    return formHasUnsavedChanges(this.element);
  }

  saved() {
    markFormSaved(this.element);
    this.submissionInProgress = false;
  }

  onBeforeUnload(event) {
    if (!this.requiresConfirmation()) return;

    event.preventDefault();
    event.returnValue = "";
  }

  onPageShow(event) {
    if (event.persisted) this.submissionInProgress = false;
  }

  onBeforeVisit(event) {
    if (!this.requiresConfirmation()) return;

    if (!navigationDecisions.has(event)) {
      // eslint-disable-next-line no-alert -- only a synchronous native confirm can block turbo:before-visit
      navigationDecisions.set(event, window.confirm(this.messageValue));
    }

    if (!navigationDecisions.get(event)) {
      event.preventDefault();
      return;
    }

    this.saved();
  }

  onSubmit() {
    if (this.element.dataset.isDrawerForm === "true") return;

    this.startSubmission();
  }

  onSubmissionStart() {
    this.startSubmission();
  }

  onTurboSubmitEnd(event) {
    if (event.target !== this.element) return;

    this.submissionInProgress = false;
    if (event.detail.success) this.saved();
  }

  onReset() {
    queueMicrotask(() => this.saved());
  }

  onSaved() {
    this.saved();
  }

  startSubmission() {
    this.submissionInProgress = true;
    writePendingSubmission(this.element);
  }

  requiresConfirmation() {
    return (
      this.element.isConnected &&
      !this.submissionInProgress &&
      formHasUnsavedChanges(this.element)
    );
  }
}
