import yearSelectPlugin from "flatpickr-year-select-plugin";

function relocateYearSelect(_selectedDates, _dateStr, fp) {
  const monthNav = (fp.monthNavs && fp.monthNavs[0]) || fp.monthNav;
  const monthContainer = monthNav?.querySelector(".flatpickr-current-month");

  if (fp.yearSelectContainer && monthContainer) {
    monthContainer.appendChild(fp.yearSelectContainer);
  }
}

export function yearSelectOptions(el, extraHooks = {}) {
  const useDefaultYearSelector = el?.dataset?.defaultYearSelector === "true";

  const opts = {
    minDate:
      el?.dataset?.minDate || new Date(new Date().getFullYear() - 50, 0, 1),
    maxDate:
      el?.dataset?.maxDate || new Date(new Date().getFullYear() + 50, 11, 31),
    onReady: extraHooks.onReady || [],
  };

  if (!useDefaultYearSelector) {
    opts.plugins = [yearSelectPlugin({ start: 50, end: 50 })];
    opts.onReady = [relocateYearSelect].concat(extraHooks.onReady || []);
  }

  return opts;
}
