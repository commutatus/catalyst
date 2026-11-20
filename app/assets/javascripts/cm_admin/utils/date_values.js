// Dates are "YYYY-MM-DD" and times "HH:MM" (24-hour), read and written in local time so a date
// never shifts with the browser's timezone.

export const pad = (number) => String(number).padStart(2, "0");

export const isoDate = (date) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;

export function toLocalDate(date, time = "00:00") {
  const [year, month, day] = date.split("-").map(Number);
  const [hours, minutes] = time.split(":").map(Number);
  return new Date(year, month - 1, day, hours, minutes);
}

// The YYYY-MM-DD prefix of `value`, or null when it isn't a real date.
export const parseIsoDate = (value) => {
  const iso = /^\d{4}-\d{2}-\d{2}/.exec(value)?.[0];
  if (!iso) return null;
  const [year, month, day] = iso.split("-").map(Number);
  const date = new Date(year, month - 1, day);
  const valid =
    date.getFullYear() === year &&
    date.getMonth() === month - 1 &&
    date.getDate() === day;
  return valid ? iso : null;
};

// The wall-clock { date, time } of `instant` in `timezone`.
export function wallTimeIn(instant, timezone) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-US", {
      timeZone: timezone,
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    })
      .formatToParts(instant)
      .map(({ type, value }) => [type, value]),
  );
  return {
    date: `${parts.year}-${parts.month}-${parts.day}`,
    time: `${parts.hour}:${parts.minute}`,
  };
}

const utcOf = (date, time) => {
  const [year, month, day] = date.split("-").map(Number);
  const [hours, minutes] = time.split(":").map(Number);
  return Date.UTC(year, month - 1, day, hours, minutes);
};

// The UTC instant whose wall-clock time in `timezone` is `date` `time`.
export function instantFor(date, time, timezone) {
  const wanted = utcOf(date, time);
  const wall = wallTimeIn(new Date(wanted), timezone);
  return new Date(2 * wanted - utcOf(wall.date, wall.time));
}

// "HH:MM" as Vanilla Calendar Pro's `selectedTime`: "14:30", or "02:30 PM" on a 12-hour clock.
export function toCalendarTime(time, clock) {
  const [hours, minutes] = time.split(":").map(Number);
  if (clock === 24) return `${pad(hours)}:${pad(minutes)}`;
  return `${pad(hours % 12 || 12)}:${pad(minutes)} ${hours < 12 ? "AM" : "PM"}`;
}

export function fromCalendarTime({
  selectedHours,
  selectedMinutes,
  selectedKeeping,
}) {
  let hours = Number(selectedHours) % (selectedKeeping ? 12 : 24);
  if (selectedKeeping === "PM") hours += 12;
  return `${pad(hours)}:${pad(Number(selectedMinutes))}`;
}
