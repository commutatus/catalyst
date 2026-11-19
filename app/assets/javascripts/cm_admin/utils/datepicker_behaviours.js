// Host apps can still render a bare `<input data-behaviour="date-only|date-time">`, or a date
// filter input, without the datepicker controller markup. Attach the controller to those.
const LEGACY_SELECTOR = [
  "input[data-behaviour='date-only']",
  "input[data-behaviour='date-time']",
  "input[data-filter-target='filter'][data-filter-type='date']",
].join(", ");

function attachDatepicker(input) {
  if (input.type === "hidden") return;
  if (input.closest("[data-controller~='datepicker']")) return;
  input.dataset.controller = [input.dataset.controller, "datepicker"]
    .filter(Boolean)
    .join(" ");
}

export function attachDatepickers(root = document) {
  if (root.matches?.(LEGACY_SELECTOR)) attachDatepicker(root);
  root.querySelectorAll?.(LEGACY_SELECTOR).forEach(attachDatepicker);
}

export function observeDatepickerBehaviours() {
  attachDatepickers();
  new MutationObserver((mutations) => {
    mutations.forEach((mutation) =>
      mutation.addedNodes.forEach((node) => {
        if (node.nodeType === Node.ELEMENT_NODE) attachDatepickers(node);
      }),
    );
  }).observe(document.documentElement, { childList: true, subtree: true });
}
