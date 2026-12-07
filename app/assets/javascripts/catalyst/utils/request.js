import { csrfToken } from "catalyst/utils/dom";

// Same-origin request with the headers $.ajax sent: the CSRF token, and
// X-Requested-With so request.xhr? stays true on the Rails side.
function headers(accept) {
  return {
    Accept: accept,
    "X-CSRF-Token": csrfToken() ?? "",
    "X-Requested-With": "XMLHttpRequest",
  };
}

export async function requestJSON(url, { method = "GET", body } = {}) {
  const response = await fetch(url, {
    method,
    body,
    headers: headers("application/json"),
    credentials: "same-origin",
  });
  const data = await response.json().catch(() => null);
  return { ok: response.ok, status: response.status, data };
}

export async function requestHTML(url) {
  const response = await fetch(url, {
    headers: headers("text/html"),
    credentials: "same-origin",
  });
  if (!response.ok) throw new Error(`Request failed: ${response.status}`);
  return response.text();
}
