import yearSelectPlugin from "flatpickr-year-select-plugin";

function relocateYearSelect(_selectedDates, _dateStr, fp) {
  const monthNav = (fp.monthNavs && fp.monthNavs[0]) || fp.monthNav;
  const monthContainer = monthNav?.querySelector(".flatpickr-current-month");

  if (fp.yearSelectContainer && monthContainer) {
    monthContainer.appendChild(fp.yearSelectContainer);
  }
}

export function yearSelectOptions(el, extraHooks = {}) {
  const opts = {
    plugins: [yearSelectPlugin({ start: 50, end: 50 })],
    onReady: [relocateYearSelect].concat(extraHooks.onReady || []),
  };

  if (el?.dataset?.minDate) opts.minDate = el.dataset.minDate;
  if (el?.dataset?.maxDate) opts.maxDate = el.dataset.maxDate;

  return opts;
}
