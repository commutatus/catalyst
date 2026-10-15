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

export function yearSelectOptions(el, extraHooks = {}) {
  const useDefaultYearSelector = el?.dataset?.defaultYearSelector === "true";
  const onReadyHooks = extraHooks.onReady || [];
  const minDate = toDate(el?.dataset?.minDate);
  const maxDate = toDate(el?.dataset?.maxDate);

  const opts = {};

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
