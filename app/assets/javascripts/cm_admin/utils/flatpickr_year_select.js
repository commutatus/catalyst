import { addYears, endOfYear, startOfYear, subYears } from "date-fns";
import yearSelectPlugin from "flatpickr-year-select-plugin";

function relocateYearSelect(_selectedDates, _dateStr, fp) {
  const monthNav = (fp.monthNavs && fp.monthNavs[0]) || fp.monthNav;
  const monthContainer = monthNav?.querySelector(".flatpickr-current-month");

  if (fp.yearSelectContainer && monthContainer) {
    monthContainer.appendChild(fp.yearSelectContainer);
  }
}

function markDefaultYearSelector(_selectedDates, _dateStr, fp) {
  fp.calendarContainer?.classList.add("flatpickr-default-year-selector");
}

function toDate(value) {
  const iso = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);

  return iso
    ? new Date(Number(iso[1]), Number(iso[2]) - 1, Number(iso[3]))
    : value;
}

const CALENDAR_GAP = 2;

// Bootstrap 6 dialogs are native <dialog> elements shown in the browser's top layer, so a
// calendar appended to <body> (flatpickr's default) renders underneath the dialog and its
// backdrop. Inside a dialog, append the calendar to the dialog itself and position it in the
// dialog's coordinates (the dialog is its containing block), below the input or above it when
// there is no room below.
function positionInDialog(fp, dialog, customElement) {
  const calendar = fp.calendarContainer;
  const input = customElement || fp._positionElement || fp.altInput || fp.input;
  const inputRect = input.getBoundingClientRect();
  const dialogRect = dialog.getBoundingClientRect();
  const calendarHeight = calendar.offsetHeight;
  const showAbove =
    window.innerHeight - inputRect.bottom < calendarHeight + CALENDAR_GAP &&
    inputRect.top > calendarHeight + CALENDAR_GAP;
  const viewportTop = showAbove
    ? inputRect.top - calendarHeight - CALENDAR_GAP
    : inputRect.bottom + CALENDAR_GAP;

  calendar.classList.toggle("arrowTop", !showAbove);
  calendar.classList.toggle("arrowBottom", showAbove);
  calendar.style.top = `${viewportTop - dialogRect.top - dialog.clientTop}px`;
  calendar.style.left = `${inputRect.left - dialogRect.left - dialog.clientLeft}px`;
  calendar.style.right = "auto";
}

export function dialogPlacementOptions(el) {
  const dialog = el?.closest?.("dialog");
  if (!dialog) return {};

  return {
    appendTo: dialog,
    position: (fp, customElement) =>
      positionInDialog(fp, dialog, customElement),
  };
}

export function yearSelectOptions(el, extraHooks = {}) {
  const useDefaultYearSelector = el?.dataset?.defaultYearSelector === "true";
  const onReadyHooks = extraHooks.onReady || [];
  const minDate = toDate(el?.dataset?.minDate);
  const maxDate = toDate(el?.dataset?.maxDate);

  // Every CM Admin date picker builds its options from here, so dialog placement is set here too.
  const opts = { ...dialogPlacementOptions(el) };

  if (useDefaultYearSelector) {
    opts.minDate = minDate;
    opts.maxDate = maxDate;
    opts.onReady = [markDefaultYearSelector].concat(onReadyHooks);
  } else {
    opts.minDate = minDate || startOfYear(subYears(new Date(), 50));
    opts.maxDate = maxDate || endOfYear(addYears(new Date(), 50));
    opts.plugins = [yearSelectPlugin({ start: 50, end: 50 })];
    opts.onReady = [relocateYearSelect].concat(onReadyHooks);
  }

  return opts;
}
