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

export function yearSelectOptions(el, extraHooks = {}) {
  const useDefaultYearSelector = el?.dataset?.defaultYearSelector === "true";

  const opts = {
    onReady: extraHooks.onReady || [],
  };

  if (useDefaultYearSelector) {
    opts.minDate = el?.dataset?.minDate;
    opts.maxDate = el?.dataset?.maxDate;
    opts.onReady = [markDefaultYearSelector].concat(extraHooks.onReady || []);
  } else {
    opts.minDate =
      el?.dataset?.minDate || new Date(new Date().getFullYear() - 50, 0, 1);
    opts.maxDate =
      el?.dataset?.maxDate || new Date(new Date().getFullYear() + 50, 11, 31);
    opts.plugins = [yearSelectPlugin({ start: 50, end: 50 })];
    opts.onReady = [relocateYearSelect].concat(extraHooks.onReady || []);
  }

  return opts;
}
