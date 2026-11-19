// Formats dates with the token syntax of `CmAdmin.config.display_date_format` and
// `display_datetime_format` (e.g. "M d, Y, h:i K"), so existing host configs keep working.
// Supported tokens: d j D l w J F M m n Y y H G h i S s K U. Prefix a character with "\\" to
// print it literally.

const MONTHS = [
  "January",
  "February",
  "March",
  "April",
  "May",
  "June",
  "July",
  "August",
  "September",
  "October",
  "November",
  "December",
];
const WEEKDAYS = [
  "Sunday",
  "Monday",
  "Tuesday",
  "Wednesday",
  "Thursday",
  "Friday",
  "Saturday",
];

const pad = (number) => String(number).padStart(2, "0");
const hours12 = (date) => date.getHours() % 12 || 12;
const ordinal = (day) => {
  if (day > 3 && day < 21) return "th";
  return ["th", "st", "nd", "rd"][day % 10] || "th";
};

const TOKENS = {
  d: (date) => pad(date.getDate()),
  j: (date) => String(date.getDate()),
  J: (date) => `${date.getDate()}${ordinal(date.getDate())}`,
  D: (date) => WEEKDAYS[date.getDay()].slice(0, 3),
  l: (date) => WEEKDAYS[date.getDay()],
  w: (date) => String(date.getDay()),
  F: (date) => MONTHS[date.getMonth()],
  M: (date) => MONTHS[date.getMonth()].slice(0, 3),
  m: (date) => pad(date.getMonth() + 1),
  n: (date) => String(date.getMonth() + 1),
  Y: (date) => String(date.getFullYear()),
  y: (date) => String(date.getFullYear()).slice(-2),
  H: (date) => pad(date.getHours()),
  G: (date) => pad(hours12(date)),
  h: (date) => String(hours12(date)),
  i: (date) => pad(date.getMinutes()),
  S: (date) => pad(date.getSeconds()),
  s: (date) => String(date.getSeconds()),
  K: (date) => (date.getHours() < 12 ? "AM" : "PM"),
  U: (date) => String(Math.floor(date.getTime() / 1000)),
};

export function formatDate(date, format) {
  let output = "";
  for (let index = 0; index < format.length; index++) {
    const char = format[index];
    if (char === "\\" && index + 1 < format.length) {
      output += format[++index];
    } else {
      output += TOKENS[char] ? TOKENS[char](date) : char;
    }
  }
  return output;
}
