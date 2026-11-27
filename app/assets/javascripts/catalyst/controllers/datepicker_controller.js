import { Controller } from "@hotwired/stimulus";
import { Calendar, time } from "vanilla-calendar-pro";

import {
  formatDateValue,
  instantFor,
  parseDateValue,
  parseIsoDate,
  to12Hour,
  to24Hour,
  wallTimeIn,
} from "catalyst/utils/date_values";

const YEAR_SPAN = 50;
const CALENDAR_GAP = 4;
const MIDNIGHT = "00:00";
const DATE = /\d{4}-\d{2}-\d{2}/g;
const TIME = /[T ](\d{1,2}):(\d{2})/;
const HAS_OFFSET = /(Z|[+-]\d{2}:?\d{2})$/i;
const RANGE_SEPARATOR = " to ";
const DEFAULT_DATE_FORMAT = "%b %-d, %Y";
const DEFAULT_DATETIME_FORMAT = "%b %-d, %Y, %-I:%M %p";
const INPUT_VALUE = Object.getOwnPropertyDescriptor(
  HTMLInputElement.prototype,
  "value",
);

const browserTimezone = () => Intl.DateTimeFormat().resolvedOptions().timeZone;

export default class extends Controller {
  static targets = ["input", "value", "clearBtn"];
  static values = { mode: String };

  connect() {
    if (this.hasInputTarget)
      this.observeValue(this.inputTarget, this.displayWritten);
    if (this.hasValueTarget)
      this.observeValue(this.valueTarget, this.valueWritten);
    ({ dates: this.dates, time: this.time } = this.parse(
      this.valueTarget.value,
    ));
    this.calendar = new Calendar(this.inputTarget, this.calendarOptions());
    this.calendar.init();
    this.render();
    this.notifiedValue = this.valueTarget.value;

    this.element.addEventListener("change", this.typed);
    document.addEventListener("focusin", this.focusMoved);
    document.addEventListener("turbo:before-cache", this.teardown);
  }

  disconnect() {
    this.element.removeEventListener("change", this.typed);
    document.removeEventListener("focusin", this.focusMoved);
    document.removeEventListener("turbo:before-cache", this.teardown);
    if (this.hasInputTarget) this.inputTarget.__ctValueWrite = null;
    if (this.hasValueTarget) this.valueTarget.__ctValueWrite = null;
    this.teardown();
  }

  observeValue(input, handler) {
    if (!Object.prototype.hasOwnProperty.call(input, "value")) {
      Object.defineProperty(input, "value", {
        configurable: true,
        enumerable: true,
        get: () => INPUT_VALUE.get.call(input),
        set: (next) => {
          INPUT_VALUE.set.call(input, next);
          input.__ctValueWrite?.(INPUT_VALUE.get.call(input));
        },
      });
    }
    input.__ctValueWrite = (next) => {
      if (!this.writing) handler(next);
    };
  }

  displayWritten = (text) => this.commitDisplay(text);

  valueWritten = () => this.refresh();

  open() {
    this.inputTarget.click();
  }

  refresh() {
    this.update(this.valueTarget.value);
    this.notifiedValue = this.valueTarget.value;
  }

  clear() {
    this.update("", { notify: true });
  }

  teardown = () => {
    this.calendar?.destroy();
    this.calendar = null;
  };

  get datetime() {
    return this.modeValue === "datetime";
  }

  get range() {
    return this.modeValue === "date_range";
  }

  get timezone() {
    const zone = this.inputTarget.dataset.timezone;
    return zone === "user_timezone" ? browserTimezone() : zone;
  }

  get displayFormat() {
    const config = window.catalystConfig || {};
    return this.datetime
      ? config.displayDateTimeFormat || DEFAULT_DATETIME_FORMAT
      : config.displayDateFormat || DEFAULT_DATE_FORMAT;
  }

  calendarOptions() {
    const { minDate, maxDate, defaultYearSelector } = this.inputTarget.dataset;
    const year = new Date().getFullYear();
    const wide = defaultYearSelector === "true";

    return {
      extensions: [time],
      inputMode: true,
      positionToInput: "auto",
      themeAttrDetect: "[data-bs-theme]",
      selectionDatesMode: this.range ? "multiple-ranged" : "single",
      selectionTimeMode: this.datetime && 12,
      selectedDates: this.dates,
      selectedTime: this.datetime ? to12Hour(this.time) : undefined,
      enableJumpToSelectedDate: true,
      enableDateToggle: false,
      dateMin: minDate || (wide ? "1900-01-01" : `${year - YEAR_SPAN}-01-01`),
      dateMax: maxDate || (wide ? "2199-12-31" : `${year + YEAR_SPAN}-12-31`),
      onInit: ({ context }) => this.prepare(context.mainElement),
      onShow: ({ context }) => this.placeInDialog(context.mainElement),
      onChangeToInput: ({ context }) => this.picked(context),
      onHide: () => this.closed(),
    };
  }

  parse(value) {
    const raw = (value || "").trim();
    if (this.datetime && HAS_OFFSET.test(raw)) {
      const instant = new Date(raw);
      if (Number.isNaN(instant.getTime())) return { dates: [], time: MIDNIGHT };
      const wall = wallTimeIn(instant, this.timezone || browserTimezone());
      return { dates: [wall.date], time: wall.time };
    }

    let dates = (raw.match(DATE) || []).slice(0, this.range ? 2 : 1).sort();
    if (!dates.every(parseIsoDate)) dates = [];
    if (this.range && dates.length === 1) dates.push(dates[0]);
    const [, hours, minutes] = TIME.exec(raw) || [];
    return {
      dates,
      time: hours ? `${hours.padStart(2, "0")}:${minutes}` : MIDNIGHT,
    };
  }

  serialize() {
    const [date] = this.dates;
    if (!date) return "";
    if (this.range) return `${date}${RANGE_SEPARATOR}${this.dates.at(-1)}`;
    if (!this.datetime) return date;
    if (!this.timezone) return `${date}T${this.time}`;
    const instant = instantFor(date, this.time, this.timezone);
    return `${instant.toISOString().slice(0, 16)}:00Z`;
  }

  display() {
    return [...new Set(this.dates)]
      .map((date) => formatDateValue(date, this.time, this.displayFormat))
      .join(RANGE_SEPARATOR);
  }

  readTyped(text) {
    const values = text
      .split(RANGE_SEPARATOR)
      .map((part) => parseDateValue(part, this.displayFormat));
    if (values.every(Boolean))
      return values
        .map(({ date, time }) => (this.datetime ? `${date}T${time}` : date))
        .join(RANGE_SEPARATOR);
    return this.parse(text).dates.length ? text : null;
  }

  update(value, { notify = false } = {}) {
    ({ dates: this.dates, time: this.time } = this.parse(value));
    this.calendar?.set({
      selectedDates: this.dates,
      selectedTime: this.datetime ? to12Hour(this.time) : undefined,
    });
    this.render({ notify });
  }

  picked({ selectedDates, selectedTime, dateToday }) {
    this.dates = [...selectedDates];
    if (this.datetime) {
      this.time = to24Hour(selectedTime);
      if (!this.dates.length)
        return this.update(`${dateToday}T${this.time}`, { notify: true });
    }

    this.render({ notify: !this.range });
    if (!this.datetime && this.dates.length === (this.range ? 2 : 1))
      this.calendar.hide();
  }

  closed() {
    if (this.range && this.dates.length === 1) this.update(this.serialize());
    this.notify();
  }

  typed = ({ target }) => {
    if (target === this.inputTarget) this.commitDisplay(target.value);
  };

  commitDisplay(text) {
    const trimmed = text.trim();
    const value = trimmed && this.readTyped(trimmed);
    if (trimmed && !value) return this.render();
    this.update(value, { notify: true });
  }

  focusMoved = ({ target }) => {
    const calendar = this.calendar?.context.mainElement;
    if (target !== this.inputTarget && !calendar?.contains(target))
      this.calendar?.hide();
  };

  render({ notify = false } = {}) {
    const hasValue = this.dates.length > 0;
    this.writing = true;
    try {
      this.inputTarget.value = this.display();
      this.valueTarget.value = this.serialize();
    } finally {
      this.writing = false;
    }
    this.clearBtnTargets.forEach((button) =>
      button.classList.toggle("hidden", !hasValue),
    );
    this.inputTarget
      .closest(".form-floating")
      ?.classList.toggle("active", hasValue);

    if (notify) this.notify();
  }

  notify() {
    if (this.valueTarget.value === this.notifiedValue) return;
    this.notifiedValue = this.valueTarget.value;
    this.valueTarget.dispatchEvent(new Event("change", { bubbles: true }));
  }

  prepare(calendar) {
    const theme = this.element.closest("[data-bs-theme]")?.dataset.bsTheme;
    if (theme) calendar.dataset.bsTheme = theme;
    ["click", "keyup"].forEach((type) =>
      calendar.addEventListener(type, (event) => event.stopPropagation()),
    );
  }

  placeInDialog(calendar) {
    const dialog = this.inputTarget.closest("dialog");
    if (!dialog) return;

    if (calendar.parentElement !== dialog) dialog.appendChild(calendar);
    const input = this.inputTarget.getBoundingClientRect();
    const box = dialog.getBoundingClientRect();
    const height = calendar.offsetHeight + CALENDAR_GAP;
    const belowRoom = Math.min(window.innerHeight, box.bottom) - input.bottom;
    const aboveRoom = input.top - Math.max(0, box.top);
    const above = belowRoom < height && aboveRoom > belowRoom;
    const top = above ? input.top - height : input.bottom + CALENDAR_GAP;
    const left = Math.max(
      box.left,
      Math.min(input.left, box.right - calendar.offsetWidth),
    );

    calendar.style.top = `${top - box.top - dialog.clientTop + dialog.scrollTop}px`;
    calendar.style.left = `${left - box.left - dialog.clientLeft + dialog.scrollLeft}px`;
  }
}
