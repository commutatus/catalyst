import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import { formatDate } from "cm_admin/utils/date_format";

// Wraps Bootstrap 6's Datepicker for date, datetime and date range inputs.
//
// The visible input (the `input` target, or the controller element itself) shows the formatted
// date and holds the picker. The submitted value lives in a hidden input (the `value` target,
// created from the visible input's `name` when absent) in ISO form:
//   date      YYYY-MM-DD
//   datetime  YYYY-MM-DDTHH:MM, or a UTC timestamp (YYYY-MM-DDTHH:MM:00Z) for fields with
//             `data-converted-time` (form fields with a `timezone:` option)
//   range     "YYYY-MM-DD to YYYY-MM-DD", the format the date filters send
//
// Datetime fields pair the picker with a native time input (the `time` target, created when
// absent): the Datepicker bundled with Bootstrap 6 ships without Vanilla Calendar Pro's time
// extension and doesn't allow adding it.
//
// The mode comes from `data-datepicker-mode-value`, else from the visible input's
// `data-behaviour` (date-only / date-time) or a date filter's `data-filter-type`.
// The visible input also reads `data-min-date` / `data-max-date` (YYYY-MM-DD or "today"),
// `data-default-year-selector`, `data-timezone` and `data-user-timezone`.

const RANGE_SEPARATOR = " to ";
const YEAR_SPAN = 50;
// Without a ±50 year limit, still keep the year grid to a usable span.
const UNBOUNDED_MIN = "1900-01-01";
const UNBOUNDED_MAX = "2199-12-31";
const CALENDAR_GAP = 4;

const DEFAULT_DATE_FORMAT = "M d, Y";

const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})/;
const DMY_DATE = /^(\d{2})-(\d{2})-(\d{4})/;
const TIME = /[T ](\d{1,2}):(\d{2})/;
const HAS_OFFSET = /(Z|[+-]\d{2}:?\d{2})$/i;

const pad = (number) => String(number).padStart(2, "0");
const isoDate = (date) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
const browserTimezone = () => Intl.DateTimeFormat().resolvedOptions().timeZone;

function toLocalDate(dateString, time = "00:00") {
  const [year, month, day] = dateString.split("-").map(Number);
  const [hours, minutes] = time.split(":").map(Number);
  return new Date(year, month - 1, day, hours, minutes);
}

// Accepts YYYY-MM-DD and the DD-MM-YYYY values flatpickr used to submit.
function parseDatePart(value) {
  const iso = ISO_DATE.exec(value);
  if (iso) return `${iso[1]}-${iso[2]}-${iso[3]}`;
  const dmy = DMY_DATE.exec(value);
  if (dmy) return `${dmy[3]}-${dmy[2]}-${dmy[1]}`;
  return null;
}

// The wall-clock date and time of `instant` in `timezone`.
function wallTimeIn(instant, timezone) {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: timezone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(instant);
  const get = (type) => parts.find((part) => part.type === type).value;
  return {
    date: `${get("year")}-${get("month")}-${get("day")}`,
    time: `${get("hour")}:${get("minute")}`,
  };
}

// The instant whose wall-clock time in `timezone` is `date` `time`.
function instantFor(date, time, timezone) {
  const [year, month, day] = date.split("-").map(Number);
  const [hours, minutes] = time.split(":").map(Number);
  const wanted = Date.UTC(year, month - 1, day, hours, minutes);
  const wall = wallTimeIn(new Date(wanted), timezone);
  const [gotYear, gotMonth, gotDay] = wall.date.split("-").map(Number);
  const [gotHours, gotMinutes] = wall.time.split(":").map(Number);
  const got = Date.UTC(gotYear, gotMonth - 1, gotDay, gotHours, gotMinutes);
  return new Date(wanted - (got - wanted));
}

function resolveLimit(value) {
  if (!value) return null;
  if (value === "today") return isoDate(new Date());
  return parseDatePart(value);
}

export default class extends Controller {
  static targets = ["input", "value", "time", "clearBtn"];
  static values = { mode: String, format: String };

  connect() {
    this.field = this.hasInputTarget ? this.inputTarget : this.element;
    if (!(this.field instanceof HTMLInputElement) || this.picker) return;

    this.mode = this.modeValue || this.modeFromField();
    this.hidden = this.ensureValueInput();
    this.timeInput = this.mode === "datetime" ? this.ensureTimeInput() : null;
    ({ dates: this.dates, time: this.time } = this.parse(this.hidden.value));

    // Bootstrap parses the input's own value with `new Date()` on init, which would shift UTC
    // timestamps to the browser's day. Start it empty and pass the parsed dates instead.
    this.field.value = "";
    this.picker = new bootstrap.Datepicker(this.field, this.pickerOptions());
    this.bindEvents();
    this.render();
  }

  disconnect() {
    this.teardown();
  }

  // Sets the value from a submitted-format string (see the top of this file).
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

  // Disposes the picker and puts the markup back the way the server rendered it, so a Turbo
  // cache snapshot or a reconnect (e.g. after a nested form row is dragged) starts cleanly.
  teardown() {
    if (!this.picker) return;

    this.unbindEvents();
    this.picker.dispose();
    this.picker = null;
    this.field.value = this.hidden.value;
    if (this.createdHidden) {
      this.field.name = this.hidden.name;
      this.hidden.remove();
      this.createdHidden = false;
    }
    if (this.createdTimeInput) {
      this.timeInput.remove();
      this.createdTimeInput = false;
    }
  }

  modeFromField() {
    const { behaviour, filterType } = this.field.dataset;
    if (behaviour === "date-time") return "datetime";
    if (filterType === "date") return "range";
    return "date";
  }

  ensureValueInput() {
    if (this.hasValueTarget) return this.valueTarget;

    const hidden = document.createElement("input");
    hidden.type = "hidden";
    hidden.name = this.field.name;
    hidden.value = this.field.value;
    hidden.disabled = this.field.disabled;
    this.field.removeAttribute("name");
    this.field.after(hidden);
    this.createdHidden = true;
    return hidden;
  }

  ensureTimeInput() {
    if (this.hasTimeTarget) return this.timeTarget;

    const input = document.createElement("input");
    input.type = "time";
    input.step = 60;
    input.className = "field-control datepicker-time";
    if (this.field.id) input.id = `${this.field.id}_time`;
    input.setAttribute("aria-label", "Time");
    input.disabled = this.field.disabled;
    input.readOnly = this.field.readOnly;
    this.field.after(input);
    this.createdTimeInput = true;
    return input;
  }

  get convertedTime() {
    return this.field.dataset.convertedTime === "true";
  }

  get timezone() {
    if (this.field.dataset.userTimezone === "true") return browserTimezone();
    return this.field.dataset.timezone || browserTimezone();
  }

  get displayFormat() {
    if (this.hasFormatValue) return this.formatValue;
    return window.cmAdminConfig?.displayDateFormat || DEFAULT_DATE_FORMAT;
  }

  // Reads a submitted value into { dates: [YYYY-MM-DD...], time: "HH:MM" | null }.
  parse(value) {
    const raw = (value || "").trim();
    if (!raw) return { dates: [], time: null };

    if (this.mode === "range") {
      const dates = raw.split(RANGE_SEPARATOR).map(parseDatePart);
      return { dates: dates.every(Boolean) ? dates : [], time: null };
    }

    if (this.mode === "datetime" && HAS_OFFSET.test(raw)) {
      const instant = new Date(raw);
      if (Number.isNaN(instant.getTime())) return { dates: [], time: null };
      const wall = wallTimeIn(instant, this.timezone);
      return { dates: [wall.date], time: wall.time };
    }

    const date = parseDatePart(raw);
    if (!date) return { dates: [], time: null };
    const time = TIME.exec(raw);
    return {
      dates: [date],
      time: time ? `${pad(time[1])}:${time[2]}` : null,
    };
  }

  serialize() {
    const [first] = this.dates;
    if (!first) return "";

    if (this.mode === "range") {
      const last = this.dates[this.dates.length - 1];
      return first === last ? first : `${first}${RANGE_SEPARATOR}${last}`;
    }
    if (this.mode === "date") return first;

    const time = this.time || "00:00";
    if (!this.convertedTime) return `${first}T${time}`;
    const instant = instantFor(first, time, this.timezone);
    return `${instant.toISOString().slice(0, 16)}:00Z`;
  }

  display() {
    if (!this.dates.length) return "";

    if (this.mode === "range") {
      const first = this.dates[0];
      const last = this.dates[this.dates.length - 1];
      const format = (date) =>
        formatDate(toLocalDate(date), this.displayFormat);
      return first === last
        ? format(first)
        : `${format(first)}${RANGE_SEPARATOR}${format(last)}`;
    }

    return formatDate(toLocalDate(this.dates[0]), this.displayFormat);
  }

  pickerOptions() {
    const { minDate, maxDate, defaultYearSelector } = this.field.dataset;
    const thisYear = new Date().getFullYear();
    const unbounded = defaultYearSelector === "true";
    const vcpOptions = {
      // Re-clicking the selected day shouldn't clear a single date; the clear button does that.
      enableDateToggle: this.mode === "range",
    };

    return {
      selectionMode: this.mode === "range" ? "multiple-ranged" : "single",
      selectedDates: this.pickerDates(),
      dateMin:
        resolveLimit(minDate) ||
        (unbounded ? UNBOUNDED_MIN : `${thisYear - YEAR_SPAN}-01-01`),
      dateMax:
        resolveLimit(maxDate) ||
        (unbounded ? UNBOUNDED_MAX : `${thisYear + YEAR_SPAN}-12-31`),
      dateFormat: (date) => formatDate(date, this.displayFormat),
      vcpOptions,
    };
  }

  // Vanilla Calendar Pro builds an input-mode calendar on first open, and `setSelectedDates()`
  // throws until then, so an unopened picker is rebuilt with the new dates instead.
  syncPicker() {
    if (!this.picker) return;
    if (Array.isArray(this.picker._calendar?.context?.selectedDates)) {
      this.picker.setSelectedDates(this.pickerDates());
      return;
    }
    this.picker.dispose();
    this.picker = new bootstrap.Datepicker(this.field, this.pickerOptions());
  }

  pickerDates() {
    if (this.mode !== "range" || this.dates.length < 2) return [...this.dates];
    return [`${this.dates[0]}:${this.dates[this.dates.length - 1]}`];
  }

  bindEvents() {
    this.onPickerChange = (event) => this.datesChanged(event);
    this.onTimeChange = () => this.timeChanged(this.timeInput.value || null);
    this.onTyped = (event) => this.typed(event);
    this.onShow = () => setTimeout(() => this.calendarShown());
    this.onBeforeCache = () => this.teardown();

    this.field.addEventListener("change.bs.datepicker", this.onPickerChange);
    this.timeInput?.addEventListener("change", this.onTimeChange);
    this.field.addEventListener("change", this.onTyped, { capture: true });
    this.field.addEventListener("click", this.onShow);
    this.field.addEventListener("focusin", this.onShow);
    document.addEventListener("turbo:before-cache", this.onBeforeCache);
  }

  unbindEvents() {
    this.field.removeEventListener("change.bs.datepicker", this.onPickerChange);
    this.timeInput?.removeEventListener("change", this.onTimeChange);
    this.field.removeEventListener("change", this.onTyped, { capture: true });
    this.field.removeEventListener("click", this.onShow);
    this.field.removeEventListener("focusin", this.onShow);
    document.removeEventListener("turbo:before-cache", this.onBeforeCache);
  }

  // Fired by Bootstrap on a date click. A `change.bs.datepicker` event dispatched by other code
  // after `setSelectedDates()` works too, with an optional `time` ("HH:MM") property.
  datesChanged(event) {
    this.dates = this.picker.getSelectedDates().sort();
    if (event.time) this.time = event.time;
    this.render({ notify: true });
  }

  timeChanged(time) {
    this.time = time;
    // Picking a time before a day means today, as flatpickr did.
    if (time && !this.dates.length) {
      this.dates = [isoDate(new Date())];
      this.syncPicker();
    }
    this.render({ notify: true });
  }

  // Handles a date typed into the visible input. Text that can't be read as a date reverts to
  // the previous value.
  typed(event) {
    if (this.notifying) return;
    event.stopImmediatePropagation();

    const text = this.field.value.trim();
    if (!text) {
      this.clear();
      return;
    }

    const parsed = this.parseTyped(text);
    if (!parsed) {
      this.render();
      return;
    }

    this.dates = parsed.dates;
    this.syncPicker();
    this.render({ notify: true });
  }

  // Accepts ISO / DD-MM-YYYY input, or text in the display format that Date can read
  // (e.g. "Nov 19, 2026").
  parseTyped(text) {
    const parsed = this.parse(text);
    if (parsed.dates.length) return parsed;
    if (this.mode === "range") return null;

    const date = new Date(text);
    if (Number.isNaN(date.getTime())) return null;
    return { dates: [isoDate(date)], time: null };
  }

  render({ notify = false } = {}) {
    this.field.value = this.display();
    this.hidden.value = this.serialize();
    if (this.timeInput)
      this.timeInput.value = this.dates.length ? this.time || "00:00" : "";

    const hasValue = this.dates.length > 0;
    this.clearBtnTargets.forEach((button) =>
      button.classList.toggle("hidden", !hasValue),
    );
    this.field.closest(".form-floating")?.classList.toggle("active", hasValue);

    if (!notify) return;
    // Let form listeners (unsaved changes, filters, display_if) see the new value.
    this.notifying = true;
    this.field.dispatchEvent(new Event("change", { bubbles: true }));
    this.hidden.dispatchEvent(new Event("change", { bubbles: true }));
    this.notifying = false;
  }

  calendarShown() {
    // Bootstrap doesn't expose the calendar element, so reach into Vanilla Calendar Pro's context.
    const calendar = this.picker?._calendar?.context?.mainElement;
    if (!calendar) return;

    if (!calendar.dataset.cmDatepicker) {
      calendar.dataset.cmDatepicker = "";
      // The calendar is appended to <body>, so a click in it would close a Bootstrap menu
      // (e.g. the advanced filters) with auto-close="outside" that holds the input.
      ["click", "keyup"].forEach((type) =>
        calendar.addEventListener(type, (event) => event.stopPropagation()),
      );
    }
    this.placeInDialog(calendar);
  }

  // Bootstrap 6 dialogs are native <dialog> elements in the browser's top layer, so a calendar
  // appended to <body> renders underneath them. Move it into the dialog and position it in the
  // dialog's coordinates (a top-layer dialog is the containing block), below the input or above
  // it when there is no room below.
  placeInDialog(calendar) {
    const dialog = this.field.closest("dialog");
    if (!dialog) return;

    if (calendar.parentElement !== dialog) dialog.appendChild(calendar);
    const inputRect = this.field.getBoundingClientRect();
    const dialogRect = dialog.getBoundingClientRect();
    const height = calendar.offsetHeight;
    const showAbove =
      window.innerHeight - inputRect.bottom < height + CALENDAR_GAP &&
      inputRect.top > height + CALENDAR_GAP;
    const top = showAbove
      ? inputRect.top - height - CALENDAR_GAP
      : inputRect.bottom + CALENDAR_GAP;

    calendar.style.top = `${top - dialogRect.top - dialog.clientTop + dialog.scrollTop}px`;
    calendar.style.left = `${inputRect.left - dialogRect.left - dialog.clientLeft + dialog.scrollLeft}px`;
  }
}
