import { Controller } from "@hotwired/stimulus";

function convertToUtc(date, timezone) {
  const year = date.getFullYear();
  const month = date.getMonth();
  const day = date.getDate();
  const hour = date.getHours();
  const minute = date.getMinutes();
  const second = date.getSeconds();

  const wanted = Date.UTC(year, month, day, hour, minute, second);

  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone: timezone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: false
  });

  const parts = formatter.formatToParts(new Date(wanted));
  const get = (type) => parts.find((p) => p.type === type)?.value ?? "00";

  let tzHour = parseInt(get("hour"), 10);
  if (tzHour === 24) tzHour = 0;

  const got = Date.UTC(
    parseInt(get("year"), 10),
    parseInt(get("month"), 10) - 1,
    parseInt(get("day"), 10),
    tzHour,
    parseInt(get("minute"), 10),
    parseInt(get("second"), 10)
  );

  return new Date(wanted - (got - wanted));
}

function formatUtcValue(utcDate, includeTime) {
  const dd = String(utcDate.getUTCDate()).padStart(2, "0");
  const mm = String(utcDate.getUTCMonth() + 1).padStart(2, "0");
  const yyyy = utcDate.getUTCFullYear();

  if (!includeTime) return `${dd}-${mm}-${yyyy}`;

  const hh = String(utcDate.getUTCHours()).padStart(2, "0");
  const min = String(utcDate.getUTCMinutes()).padStart(2, "0");
  return `${dd}-${mm}-${yyyy} ${hh}:${min}`;
}

function parseUtcValue(value, includeTime) {
  if (!value) return null;
  const parts = value.split(" ");
  const [dd, mm, yyyy] = parts[0].split("-").map(Number);
  if (!includeTime) return new Date(Date.UTC(yyyy, mm - 1, dd));
  const [hh, min] = (parts[1] || "0:0").split(":").map(Number);
  return new Date(Date.UTC(yyyy, mm - 1, dd, hh, min));
}

function convertFromUtc(utcDate, timezone) {
  const formatter = new Intl.DateTimeFormat("en-US", {
    timeZone: timezone,
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: false
  });

  const parts = formatter.formatToParts(utcDate);
  const get = (type) => parts.find((p) => p.type === type)?.value ?? "00";

  let tzHour = parseInt(get("hour"), 10);
  if (tzHour === 24) tzHour = 0;

  return new Date(
    parseInt(get("year"), 10),
    parseInt(get("month"), 10) - 1,
    parseInt(get("day"), 10),
    tzHour,
    parseInt(get("minute"), 10),
    parseInt(get("second"), 10)
  );
}

export default class extends Controller {
  static targets = ["input", "clearBtn"];

  connect() {
    const el = this.inputTarget;
    const isDateTime = el.dataset.behaviour === "date-time";
    const userTimezone = el.dataset.userTimezone === "true";
    const browserTimezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const timezone = el.dataset.timezone || browserTimezone;
    const floatingWrapper = el.closest(".form-floating");

    if (userTimezone && el.value) {
      const utcDate = parseUtcValue(el.value, isDateTime);
      if (utcDate) {
        const localDate = convertFromUtc(utcDate, browserTimezone);
        const dd = String(localDate.getDate()).padStart(2, "0");
        const mm = String(localDate.getMonth() + 1).padStart(2, "0");
        const yyyy = localDate.getFullYear();
        const hh = String(localDate.getHours()).padStart(2, "0");
        const min = String(localDate.getMinutes()).padStart(2, "0");
        el.value = `${dd}-${mm}-${yyyy} ${hh}:${min}`;
      }
    }

    const toggleFloatingLabel = (hasValue) => {
      if (!floatingWrapper) return;
      floatingWrapper.classList.toggle("active", hasValue);
    };

    const writeUtcValue = (selectedDates) => {
      if (!selectedDates.length) {
        delete el.dataset.utcValue;
        return;
      }
      const utcDate = convertToUtc(selectedDates[0], timezone);
      el.dataset.utcValue = formatUtcValue(utcDate, isDateTime);
    };

    const options = {
      altInput: true,
      altInputClass: "field-control",
      dateFormat: isDateTime ? "d-m-Y H:i" : "d-m-Y",
      altFormat: isDateTime
        ? (window.cmAdminConfig?.displayDateTimeFormat ?? "d M Y H:i")
        : (window.cmAdminConfig?.displayDateFormat ?? "d M Y"),
      enableTime: isDateTime,
      allowInput: !el.hasAttribute("readonly"),
      onReady: (selectedDates, _dateStr, fp) => {
        if (floatingWrapper) {
          fp.altInput.placeholder = " ";
        }
        toggleFloatingLabel(fp.selectedDates.length > 0);
        writeUtcValue(selectedDates);
      },
      onOpen: (_selectedDates, _dateStr, fp) => {
        toggleFloatingLabel(true);
      },
      onChange: (selectedDates) => {
        this.toggleClearBtn(selectedDates.length > 0);
        toggleFloatingLabel(selectedDates.length > 0);
        writeUtcValue(selectedDates);
      },
      onClose: (selectedDates, _dateStr, fp) => {
        // flatpickr sets altInput to readonly when allowInput is true (prevents
        // mobile keyboard on open). Reset it on close so manual entry still works.
        $(fp.altInput).prop("readonly", false);
        $(fp.altInput).trigger("blur");
        toggleFloatingLabel(selectedDates.length > 0);
      }
    };

    this.fp = flatpickr(el, options);
  }

  disconnect() {
    if (this.fp) {
      this.fp.destroy();
      this.fp = null;
    }
  }

  clear() {
    if (this.fp) this.fp.clear();
  }

  toggleClearBtn(show) {
    this.clearBtnTargets[0]?.classList.toggle("hidden", !show);
  }
}
