// Delegated listener: one listener on document survives Turbo swapping the
// page body. The handler gets the event and the element matching the selector.
// Event names may be separated by any run of whitespace, as with jQuery's .on().
export function delegate(eventNames, selector, handler, options) {
  eventNames
    .trim()
    .split(/\s+/)
    .forEach((eventName) => {
      document.addEventListener(
        eventName,
        (event) => {
          const element =
            event.target instanceof Element && event.target.closest(selector);
          if (element) handler(event, element);
        },
        options,
      );
    });
}

export function queryAll(selector, root = document) {
  return Array.from(root.querySelectorAll(selector));
}

export function csrfToken() {
  return document.querySelector('meta[name="csrf-token"]')?.content;
}

// Reads a data-* attribute: "true", "false", "null", numbers and JSON
// objects/arrays come back as values, the rest as strings, so markup written
// for jQuery's .data() keeps its meaning.
export function dataValue(element, name) {
  const raw = element.getAttribute(`data-${name}`);
  if (raw === null) return undefined;
  if (raw === "true") return true;
  if (raw === "false") return false;
  if (raw === "null") return null;
  if (raw === String(Number(raw))) return Number(raw);
  if (/^(?:\{[\s\S]*\}|\[[\s\S]*\])$/.test(raw)) {
    try {
      return JSON.parse(raw);
    } catch {
      return raw;
    }
  }
  return raw;
}

// Clears the inline display, and if a stylesheet still hides the element,
// forces it visible.
export function show(element) {
  element.style.display = "";
  if (getComputedStyle(element).display === "none") {
    element.style.display = "block";
  }
}

export function hide(element) {
  element.style.display = "none";
}
