// Formats and reads dates with Ruby's strftime tokens, the syntax of the `format:` option on fields
// and columns: %a %A %b %B %h %d %e %m %y %Y %H %k %I %l %M %S %p %P, the combinations
// %D %F %R %T %r, and the "-" "_" "0" "^" "#" flags.

const names = (option, count, toDate) =>
  Array.from({ length: count }, (_, index) =>
    toDate(index).toLocaleString("en-US", { [option]: "long" }),
  );
const MONTHS = names("month", 12, (index) => new Date(2000, index, 1));
const WEEKDAYS = names("weekday", 7, (index) => new Date(2000, 0, 2 + index));

const pad = (number) => String(number).padStart(2, "0");
const spacePad = (number) => String(number).padStart(2, " ");
const hours12 = (date) => date.getHours() % 12 || 12;

const TOKENS = {
  a: (date) => WEEKDAYS[date.getDay()].slice(0, 3),
  A: (date) => WEEKDAYS[date.getDay()],
  b: (date) => MONTHS[date.getMonth()].slice(0, 3),
  h: (date) => MONTHS[date.getMonth()].slice(0, 3),
  B: (date) => MONTHS[date.getMonth()],
  d: (date) => pad(date.getDate()),
  e: (date) => spacePad(date.getDate()),
  m: (date) => pad(date.getMonth() + 1),
  y: (date) => String(date.getFullYear()).slice(-2),
  Y: (date) => String(date.getFullYear()),
  H: (date) => pad(date.getHours()),
  k: (date) => spacePad(date.getHours()),
  I: (date) => pad(hours12(date)),
  l: (date) => spacePad(hours12(date)),
  M: (date) => pad(date.getMinutes()),
  S: (date) => pad(date.getSeconds()),
  p: (date) => (date.getHours() < 12 ? "AM" : "PM"),
  P: (date) => (date.getHours() < 12 ? "am" : "pm"),
};

const COMBOS = {
  D: "%m/%d/%y",
  F: "%Y-%m-%d",
  R: "%H:%M",
  T: "%H:%M:%S",
  r: "%I:%M:%S %p",
};

const FLAGS = {
  "-": (value) => value.replace(/^[0 ]+(?=.)/, ""),
  _: (value) => value.replace(/^0+(?=.)/, (zeros) => " ".repeat(zeros.length)),
  0: (value) =>
    value.replace(/^ +(?=.)/, (spaces) => "0".repeat(spaces.length)),
  "^": (value) => value.toUpperCase(),
  "#": (value, name) =>
    name === "p" ? value.toLowerCase() : value.toUpperCase(),
};

// Splits a format into literal strings and { flags, name } directives, expanding combinations.
function tokenize(format) {
  return format.split(/(%[-_0^#]*[a-zA-Z%])/).flatMap((part) => {
    const [, flags, name] = /^%([-_0^#]*)([a-zA-Z%])$/.exec(part) || [];
    if (!name) return part ? [part] : [];
    if (name === "%") return ["%"];
    if (COMBOS[name]) return tokenize(COMBOS[name]);
    return [{ flags, name }];
  });
}

export function formatDate(date, format) {
  return tokenize(format)
    .map((part) => {
      if (typeof part === "string") return part;
      const token = TOKENS[part.name];
      if (!token) return `%${part.flags}${part.name}`;
      return [...part.flags].reduce(
        (value, flag) => FLAGS[flag](value, part.name),
        token(date),
      );
    })
    .join("");
}

const directiveNames = (format) =>
  tokenize(format)
    .filter((part) => typeof part !== "string")
    .map((part) => part.name);

// True when the format shows a 24-hour hour (%H, %k) and no 12-hour hour or AM/PM.
export function is24HourClock(format) {
  const used = directiveNames(format);
  return (
    used.some((name) => "Hk".includes(name)) &&
    !used.some((name) => "IlpP".includes(name))
  );
}

// The field each directive fills when reading typed text, and what it matches.
const READERS = {
  d: ["day", "\\d{1,2}"],
  e: ["day", "\\d{1,2}"],
  m: ["month", "\\d{1,2}"],
  b: ["monthName", "[a-z]+"],
  h: ["monthName", "[a-z]+"],
  B: ["monthName", "[a-z]+"],
  Y: ["year", "\\d{4}"],
  y: ["shortYear", "\\d{2}"],
  H: ["hour", "\\d{1,2}"],
  k: ["hour", "\\d{1,2}"],
  I: ["hour", "\\d{1,2}"],
  l: ["hour", "\\d{1,2}"],
  M: ["minute", "\\d{1,2}"],
  p: ["period", "[ap]\\.?m\\.?"],
  P: ["period", "[ap]\\.?m\\.?"],
};

const escapeRegExp = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

// Reads text written in `format` into { date: "YYYY-MM-DD", time: "HH:MM" | null }, or null.
// Spacing is free, commas are optional and month names can be abbreviated.
export function parseDate(text, format) {
  const fields = [];
  const pattern = tokenize(format)
    .map((part) => {
      if (typeof part === "string") {
        return part
          .split(/\s+/)
          .filter(Boolean)
          .map((piece) => `\\s*${escapeRegExp(piece).replace(/,/g, ",?")}`)
          .join("");
      }
      const [field, source] = READERS[part.name] || [null, ".*?"];
      fields.push(field);
      return `\\s*(${source})`;
    })
    .join("");

  const match = new RegExp(`^${pattern}\\s*$`, "i").exec(text.trim());
  if (!match) return null;

  const read = {};
  fields.forEach((field, index) => field && (read[field] = match[index + 1]));

  const year = Number(read.year) || 2000 + Number(read.shortYear);
  const month = read.monthName
    ? MONTHS.findIndex((name) =>
        name.toLowerCase().startsWith(read.monthName.toLowerCase().slice(0, 3)),
      ) + 1
    : Number(read.month);
  const day = Number(read.day);
  const date = new Date(year, month - 1, day);
  if (!month || date.getMonth() !== month - 1 || date.getDate() !== day) {
    return null;
  }

  let time = null;
  if (read.hour !== undefined) {
    let hours = Number(read.hour);
    if (read.period) hours = (hours % 12) + (/^p/i.test(read.period) ? 12 : 0);
    const minutes = Number(read.minute || 0);
    if (hours > 23 || minutes > 59) return null;
    time = `${pad(hours)}:${pad(minutes)}`;
  }

  return { date: `${year}-${pad(month)}-${pad(day)}`, time };
}
