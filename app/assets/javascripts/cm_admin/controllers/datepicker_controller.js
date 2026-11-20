import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import {
  formatDate,
  is24HourClock,
  parseDate,
} from "cm_admin/utils/date_format";
import {
  fromCalendarTime,
  instantFor,
  isoDate,
  pad,
  parseIsoDate,
  toCalendarTime,
  toLocalDate,
  wallTimeIn,
} from "cm_admin/utils/date_values";
import "cm_admin/utils/datepicker_time_extension";

// Bootstrap 6 Datepicker for date, datetime and date range inputs. The visible input (the `input`
// target, or the element itself) shows the formatted value; the hidden `value` target submits
// YYYY-MM-DD, a UTC YYYY-MM-DDTHH:MM:00Z, or "YYYY-MM-DD to YYYY-MM-DD".
// Visible input options: data-min-date / data-max-date (YYYY-MM-DD or "today"),
// data-default-year-selector, data-datetime-format and data-timezone.

const RANGE_SEPARATOR = " to ";
const DEFAULT_DATE_FORMAT = "%b %-d, %Y";
const DEFAULT_DATETIME_FORMAT = "%b %-d, %Y, %-l:%M %p";
const YEAR_SPAN = 50;
const CALENDAR_GAP = 4;
const TIME = /[T ](\d{1,2}):(\d{2})/;
const HAS_OFFSET = /(Z|[+-]\d{2}:?\d{2})$/i;
const EMPTY = { dates: [], time: null };

const resolveLimit = (value) =>
  value === "today" ? isoDate(new Date()) : parseIsoDate(value);

export default class extends Controller {
  static targets = ["input", "value", "clearBtn"];
  static values = { mode: String, format: String };

  connect() {
    this.field = this.hasInputTarget ? this.inputTarget : this.element;
    if (!(this.field instanceof HTMLInputElement) || this.picker) return;

    this.mode = this.modeValue || this.modeFromField();
    this.hidden = this.ensureValueInput();
    ({ dates: this.dates, time: this.time } = this.parse(this.hidden.value));

    // Bootstrap reads the input's value with `new Date()`, shifting UTC values to the browser's day.
    this.field.value = "";
    this.createPicker();
    this.bindEvents();
    this.render();
  }

  disconnect() {
    this.teardown();
  }

  setValue(value) {
    ({ dates: this.dates, time: this.time } = this.parse(value));
    this.syncPicker();
    this.render();
  }

  clear() {
    this.dates = [];
    this.time = null;
    this.syncPicker();
    this.render({ notify: true });
  }

  // Sets the time ("HH:MM") as the calendar's time panel does; without a date, picks today.
  setTime(time) {
    if (time === this.time && this.dates.length) return;

    this.time = time;
    if (!this.dates.length) {
      this.dates = [isoDate(new Date())];
      this.picker.setSelectedDates(this.pickerDates());
    }
    this.render({ notify: true });
  }

  // Restores the server-rendered markup for Turbo's cache and reconnects.
  teardown() {
    if (!this.picker) return;

    this.unbindEvents();
    this.picker.dispose();
    this.picker = null;
    // Vanilla Calendar Pro's destroy() replaces the input with a copy.
    if (this.hasInputTarget) this.field = this.inputTarget;
    this.field.value = this.hidden.value;
    if (this.createdHidden) {
      this.field.name = this.hidden.name;
      this.hidden.remove();
      this.createdHidden = false;
    }
  }

  modeFromField() {
    const { behaviour, filterType } = this.field.dataset;
    if (behaviour === "date-time") return "datetime";
    return filterType === "date" ? "range" : "date";
  }

  // Bare inputs (e.g. `data-behaviour="date-only"` in host views) get a hidden input to submit.
  ensureValueInput() {
    if (this.hasValueTarget) return this.valueTarget;

    const name = this.field.getAttribute("name");
    const hidden = Object.assign(document.createElement("input"), {
      type: "hidden",
      name: name || "",
      value: this.field.value,
      disabled: this.field.disabled,
    });
    if (name) this.field.removeAttribute("name");
    this.field.after(hidden);
    this.createdHidden = true;
    return hidden;
  }

  get dateFormat() {
    if (this.hasFormatValue) return this.formatValue;
    return window.cmAdminConfig?.displayDateFormat || DEFAULT_DATE_FORMAT;
  }

  get displayFormat() {
    if (this.mode !== "datetime") return this.dateFormat;
    return (
      this.field.dataset.datetimeFormat ||
      window.cmAdminConfig?.displayDateTimeFormat ||
      DEFAULT_DATETIME_FORMAT
    );
  }

  get clock() {
    return is24HourClock(this.displayFormat) ? 24 : 12;
  }

  get timezone() {
    return (
      this.field.dataset.timezone ||
      Intl.DateTimeFormat().resolvedOptions().timeZone
    );
  }

  // Reads a submitted value into { dates: [YYYY-MM-DD, ...], time: "HH:MM" | null }.
  parse(value) {
    const raw = (value || "").trim();
    if (!raw) return EMPTY;

    if (this.mode === "range") {
      const dates = raw.split(RANGE_SEPARATOR).map(parseIsoDate);
      return dates.every(Boolean) ? { dates, time: null } : EMPTY;
    }
    if (this.mode === "datetime" && HAS_OFFSET.test(raw)) {
      const instant = new Date(raw);
      if (Number.isNaN(instant.getTime())) return EMPTY;
      const { date, time } = wallTimeIn(instant, this.timezone);
      return { dates: [date], time };
    }

    const date = parseIsoDate(raw);
    const time = TIME.exec(raw);
    if (!date) return EMPTY;
    return { dates: [date], time: time ? `${pad(time[1])}:${time[2]}` : null };
  }

  // Reads typed text as a submitted value or in the display format. A date typed into a datetime
  // field without a time keeps the current time.
  parseTyped(text) {
    const parsed = this.parse(text);
    if (parsed.dates.length) return parsed;

    if (this.mode === "range") {
      const dates = text
        .split(RANGE_SEPARATOR)
        .map((part) => parseDate(part, this.displayFormat)?.date);
      return dates.every(Boolean) ? { dates, time: null } : null;
    }

    const typed = parseDate(text, this.displayFormat);
    if (typed) return { dates: [typed.date], time: typed.time };
    const dateOnly =
      this.mode === "datetime" && parseDate(text, this.dateFormat);
    return dateOnly ? { dates: [dateOnly.date], time: this.time } : null;
  }

  serialize() {
    const [first] = this.dates;
    const last = this.dates.at(-1);
    if (!first) return "";
    if (this.mode === "date") return first;
    if (this.mode === "range") {
      return first === last ? first : `${first}${RANGE_SEPARATOR}${last}`;
    }

    const instant = instantFor(first, this.time || "00:00", this.timezone);
    return `${instant.toISOString().slice(0, 16)}:00Z`;
  }

  display() {
    const [first] = this.dates;
    const last = this.dates.at(-1);
    if (!first) return "";

    const format = (date, time) =>
      formatDate(toLocalDate(date, time), this.displayFormat);
    if (this.mode !== "range") return format(first, this.time || "00:00");
    return first === last
      ? format(first)
      : `${format(first)}${RANGE_SEPARATOR}${format(last)}`;
  }

  createPicker() {
    this.picker = new bootstrap.Datepicker(this.field, this.pickerOptions());
  }

  pickerOptions() {
    const { minDate, maxDate, defaultYearSelector } = this.field.dataset;
    const year = new Date().getFullYear();
    const wide = defaultYearSelector === "true";

    return {
      selectionMode: this.mode === "range" ? "multiple-ranged" : "single",
      selectedDates: this.pickerDates(),
      dateMin:
        resolveLimit(minDate) ||
        (wide ? "1900-01-01" : `${year - YEAR_SPAN}-01-01`),
      dateMax:
        resolveLimit(maxDate) ||
        (wide ? "2199-12-31" : `${year + YEAR_SPAN}-12-31`),
      dateFormat: (date) => formatDate(date, this.displayFormat),
      vcpOptions: {
        // Re-clicking the selected day shouldn't clear it; the clear button does that.
        enableDateToggle: this.mode === "range",
        ...(this.mode === "datetime" && {
          selectionTimeMode: this.clock,
          selectedTime: this.calendarTime,
          onChangeTime: (calendar) =>
            this.setTime(fromCalendarTime(calendar.context)),
        }),
      },
    };
  }

  get calendarTime() {
    return toCalendarTime(this.time || "00:00", this.clock);
  }

  pickerDates() {
    if (this.mode !== "range" || this.dates.length < 2) return [...this.dates];
    return [`${this.dates[0]}:${this.dates.at(-1)}`];
  }

  // Vanilla Calendar Pro builds the calendar on first open, `setSelectedDates()` throws until
  // then, and Bootstrap can't set the time, so those cases rebuild the picker.
  syncPicker() {
    if (!this.picker) return;

    const context = this.picker._calendar?.context;
    const timeChanged =
      this.mode === "datetime" && context?.selectedTime !== this.calendarTime;
    if (Array.isArray(context?.selectedDates) && !timeChanged) {
      this.picker.setSelectedDates(this.pickerDates());
    } else {
      this.picker.dispose();
      // dispose() replaces the input with a copy, so re-resolve it (as teardown does).
      if (this.hasInputTarget) this.field = this.inputTarget;
      this.createPicker();
    }
  }

  bindEvents() {
    this.listeners = [
      [this.field, "change.bs.datepicker", () => this.datesPicked()],
      [this.field, "change", (event) => this.typed(event), { capture: true }],
      [this.field, "click", () => this.afterShow()],
      [this.field, "focusin", () => this.afterShow()],
      [document, "turbo:before-cache", () => this.teardown()],
    ];
    this.listeners.forEach(([target, ...args]) =>
      target.addEventListener(...args),
    );
  }

  unbindEvents() {
    this.listeners.forEach(([target, ...args]) =>
      target.removeEventListener(...args),
    );
  }

  datesPicked() {
    this.dates = this.picker.getSelectedDates().sort();
    this.render({ notify: true });
  }

  // Applies typed text; text that can't be read reverts to the last value.
  typed(event) {
    if (this.notifying) return;
    event.stopImmediatePropagation();

    const text = this.field.value.trim();
    if (!text) return this.clear();

    const parsed = this.parseTyped(text);
    if (!parsed) return this.render();

    this.dates = parsed.dates;
    if (this.mode === "datetime") this.time = parsed.time;
    this.syncPicker();
    this.render({ notify: true });
  }

  render({ notify = false } = {}) {
    const hasValue = this.dates.length > 0;
    this.field.value = this.display();
    this.hidden.value = this.serialize();
    this.clearBtnTargets.forEach((button) =>
      button.classList.toggle("hidden", !hasValue),
    );
    this.field.closest(".form-floating")?.classList.toggle("active", hasValue);
    if (!notify) return;

    // Lets form listeners (unsaved changes, filters, display_if) see the new value.
    this.notifying = true;
    this.field.dispatchEvent(new Event("change", { bubbles: true }));
    this.hidden.dispatchEvent(new Event("change", { bubbles: true }));
    this.notifying = false;
  }

  // Bootstrap appends the calendar to <body>, outside the input's menu or dialog.
  afterShow() {
    setTimeout(() => {
      const calendar = this.picker?._calendar?.context?.mainElement;
      if (!calendar) return;

      if (!calendar.dataset.cmDatepicker) {
        calendar.dataset.cmDatepicker = "";
        // Keeps a calendar click from closing an auto-close="outside" menu (advanced filters).
        ["click", "keyup"].forEach((type) =>
          calendar.addEventListener(type, (event) => event.stopPropagation()),
        );
      }
      this.placeInDialog(calendar);
    });
  }

  // A native <dialog> sits in the top layer above the calendar, so move the calendar into it and
  // position it below the input, or above when there's no room.
  placeInDialog(calendar) {
    const dialog = this.field.closest("dialog");
    if (!dialog) return;

    if (calendar.parentElement !== dialog) dialog.appendChild(calendar);
    const input = this.field.getBoundingClientRect();
    const box = dialog.getBoundingClientRect();
    const height = calendar.offsetHeight + CALENDAR_GAP;
    const above =
      window.innerHeight - input.bottom < height && input.top > height;
    const top = above ? input.top - height : input.bottom + CALENDAR_GAP;

    calendar.style.top = `${top - box.top - dialog.clientTop + dialog.scrollTop}px`;
    calendar.style.left = `${input.left - box.left - dialog.clientLeft + dialog.scrollLeft}px`;
  }
}
