import * as pako from "pako";

export function encodeFilterParams(filters) {
  if (!filters || typeof filters !== "object") return "";

  const compressed = pako.deflate(JSON.stringify(filters));
  let binary = "";
  compressed.forEach((byte) => {
    binary += String.fromCharCode(byte);
  });

  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

export function decodeFilterParams(value) {
  if (!value) return {};
  if (typeof value === "object") return value;

  try {
    const base64 = value.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(
      base64.length + ((4 - (base64.length % 4)) % 4),
      "=",
    );
    const bytes = Uint8Array.from(atob(padded), (char) => char.charCodeAt(0));

    let json;
    try {
      json = pako.inflate(bytes, { to: "string" });
    } catch (_error) {
      json = new TextDecoder().decode(bytes);
    }

    const decoded = JSON.parse(json);
    if (decoded && typeof decoded === "object") return decoded;
  } catch (_error) {}

  try {
    const parsed = JSON.parse(value);
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch (_error) {
    return {};
  }
}
