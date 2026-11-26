export const VIEW_CHANGED_EVENT = "catalyst:view-changed";
export const CLEARED_VIEW_PARAM = "clear_ct_page_view";

const STORAGE_PREFIX = "catalyst:view_state:";
const VIEW_CHANGED_KEY = "catalyst:view_changed";

export function getViewState(key) {
  if (!key) return {};

  try {
    return JSON.parse(sessionStorage.getItem(STORAGE_PREFIX + key)) || {};
  } catch {
    return {};
  }
}

export function setViewState(key, state) {
  if (!key) return;

  const nextState = { ...getViewState(key), ...state };
  sessionStorage.setItem(STORAGE_PREFIX + key, JSON.stringify(nextState));
}

export function clearViewState(key) {
  if (!key) return;

  sessionStorage.removeItem(STORAGE_PREFIX + key);
}

export function markViewChanged() {
  sessionStorage.setItem(VIEW_CHANGED_KEY, "true");
}

export function takeViewChanged() {
  const changed = sessionStorage.getItem(VIEW_CHANGED_KEY) === "true";
  sessionStorage.removeItem(VIEW_CHANGED_KEY);
  return changed;
}
