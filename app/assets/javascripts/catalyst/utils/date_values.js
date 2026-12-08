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

export function instantFor(date, time, timezone) {
  const wanted = utcOf(date, time);
  const wall = wallTimeIn(new Date(wanted), timezone);
  return new Date(2 * wanted - utcOf(wall.date, wall.time));
}

export const to12Hour = (time) => {
  const [hours, minutes] = time.split(":").map(Number);
  return `${pad(hours % 12 || 12)}:${pad(minutes)} ${hours < 12 ? "AM" : "PM"}`;
};

export const to24Hour = (time) => {
  const [, hours, minutes, meridiem] =
    /(\d{1,2}):(\d{2})\s*(am|pm)?/i.exec(time) || [];
  if (!hours) return "00:00";
  const h = meridiem
    ? (Number(hours) % 12) + (meridiem.toLowerCase() === "pm" ? 12 : 0)
    : Number(hours);
  return `${pad(h)}:${minutes}`;
};

const pad = (number, length = 2) => String(number).padStart(length, "0");
const escapeLiteral = (text) =>
  text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s+/g, "\\s+");

const monthNames = (style) =>
  Array.from({ length: 12 }, (_, month) =>
    new Intl.DateTimeFormat("en", { month: style, timeZone: "UTC" }).format(
      Date.UTC(2023, month, 1),
    ),
  );
const weekdayNames = (style) =>
  Array.from({ length: 7 }, (_, day) =>
    new Intl.DateTimeFormat("en", { weekday: style, timeZone: "UTC" }).format(
      Date.UTC(2023, 0, day + 1),
    ),
  );
const indexOfName = (name, style) =>
  monthNames(style).findIndex(
    (month) => month.toLowerCase() === name.toLowerCase(),
  ) + 1;

const COMPOSITES = {
  F: "%Y-%m-%d",
  D: "%m/%d/%y",
  R: "%H:%M",
  T: "%H:%M:%S",
  r: "%I:%M:%S %p",
  v: "%e-%b-%Y",
};

const DIRECTIVES = {
  Y: { value: (p) => p.year, pad: 4, read: (p, v) => (p.year = Number(v)) },
  y: {
    value: (p) => p.year % 100,
    pad: 2,
    read: (p, v) => (p.year = 2000 + Number(v)),
  },
  m: { value: (p) => p.month, pad: 2, read: (p, v) => (p.month = Number(v)) },
  d: { value: (p) => p.day, pad: 2, read: (p, v) => (p.day = Number(v)) },
  e: {
    value: (p) => p.day,
    pad: 2,
    padChar: " ",
    read: (p, v) => (p.day = Number(v)),
  },
  B: {
    value: (p) => monthNames("long")[p.month - 1],
    read: (p, v) => (p.month = indexOfName(v, "long")),
  },
  b: {
    value: (p) => monthNames("short")[p.month - 1],
    read: (p, v) => (p.month = indexOfName(v, "short")),
  },
  h: {
    value: (p) => monthNames("short")[p.month - 1],
    read: (p, v) => (p.month = indexOfName(v, "short")),
  },
  A: { value: (p) => weekdayNames("long")[p.weekday], read: () => {} },
  a: { value: (p) => weekdayNames("short")[p.weekday], read: () => {} },
  H: { value: (p) => p.hours, pad: 2, read: (p, v) => (p.hours = Number(v)) },
  k: {
    value: (p) => p.hours,
    pad: 2,
    padChar: " ",
    read: (p, v) => (p.hours = Number(v)),
  },
  I: {
    value: (p) => p.hours % 12 || 12,
    pad: 2,
    read: (p, v) => (p.hours12 = Number(v)),
  },
  l: {
    value: (p) => p.hours % 12 || 12,
    pad: 2,
    padChar: " ",
    read: (p, v) => (p.hours12 = Number(v)),
  },
  M: {
    value: (p) => p.minutes,
    pad: 2,
    read: (p, v) => (p.minutes = Number(v)),
  },
  S: { value: () => 0, pad: 2, read: () => {} },
  p: {
    value: (p) => (p.hours < 12 ? "AM" : "PM"),
    read: (p, v) => (p.meridiem = v.toLowerCase()),
  },
  P: {
    value: (p) => (p.hours < 12 ? "am" : "pm"),
    read: (p, v) => (p.meridiem = v.toLowerCase()),
  },
  n: { value: () => "\n", literal: true },
  t: { value: () => "\t", literal: true },
  "%": { value: () => "%", literal: true },
};

const tokenizeFormat = (format) => {
  const items = [];
  let last = 0;
  for (const { 0: token, 1: flag, 2: char, index } of format.matchAll(
    /%([-_]?)(.)/g,
  )) {
    if (index > last) items.push({ literal: format.slice(last, index) });
    if (COMPOSITES[char]) items.push(...tokenizeFormat(COMPOSITES[char]));
    else items.push({ directive: char, flag });
    last = index + token.length;
  }
  if (last < format.length) items.push({ literal: format.slice(last) });
  return items;
};

const writeDirective = ({ directive, flag }, parts) => {
  const d = DIRECTIVES[directive];
  if (!d) return `%${flag || ""}${directive}`;
  const value = d.value(parts);
  if (d.pad == null) return value;
  const text = String(value);
  if (flag === "-") return text;
  return text.padStart(d.pad, flag === "_" ? " " : d.padChar || "0");
};

export function formatDateValue(date, time, format) {
  const [year, month, day] = date.split("-").map(Number);
  const [hours, minutes] = (time || "00:00").split(":").map(Number);
  const parts = {
    year,
    month,
    day,
    hours,
    minutes,
    weekday: new Date(year, month - 1, day).getDay(),
  };
  return tokenizeFormat(format)
    .map((item) => item.literal ?? writeDirective(item, parts))
    .join("");
}

function directivePattern({ pad }) {
  if (pad == null) return "[a-z]+";
  return pad === 4 ? "\\d{1,4}" : "[\\d ]{1,2}";
}

export function parseDateValue(text, format) {
  const reads = [];
  const source = tokenizeFormat(format)
    .map((item) => {
      if (item.literal != null) return escapeLiteral(item.literal);
      const d = DIRECTIVES[item.directive];
      if (!d) return escapeLiteral(`%${item.flag || ""}${item.directive}`);
      if (d.literal) return escapeLiteral(d.value());
      reads.push((parts, value) => d.read(parts, value));
      return `(${directivePattern(d)})`;
    })
    .join("");

  const match = new RegExp(`^${source}$`, "i").exec(text.trim());
  if (!match) return null;
  const parts = {};
  reads.forEach((read, index) => read(parts, match[index + 1]));

  const meridiem = parts.meridiem === "pm" ? 12 : 0;
  const hours =
    parts.hours ??
    (parts.hours12 != null ? (parts.hours12 % 12) + meridiem : 0);
  const minutes = parts.minutes || 0;
  if (parts.year == null || hours > 23 || minutes > 59) return null;
  const iso = parseIsoDate(
    `${pad(parts.year, 4)}-${pad(parts.month || 0)}-${pad(parts.day || 0)}`,
  );
  return iso && { date: iso, time: `${pad(hours)}:${pad(minutes)}` };
}
