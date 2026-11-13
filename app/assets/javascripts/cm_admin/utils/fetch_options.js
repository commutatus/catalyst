// Shared helpers for controls that load select options from the
// fetch_options endpoint (signed `fetch_config` on fields and filters).

// Current selections of a sibling filter chip — dependent_fields on filters
// name other filters' db_column_name, and the chip toggle holds the
// comma-joined selected values.
export function siblingFilterValues(element, name) {
  const scope = element.closest(".cm-filters-v2") ?? document;
  return [...scope.querySelectorAll(`[data-db-column="${CSS.escape(name)}"]`)]
    .flatMap((toggle) => (toggle.value || "").split(","))
    .filter(Boolean);
}

export async function fetchOptionPairs(
  fetchUrl,
  search,
  dependentFields,
  resolveValues,
  signal
) {
  const url = new URL(fetchUrl, window.location.origin);
  url.searchParams.set("search", search);
  Object.entries(dependentFields).forEach(([field, name]) => {
    const values = resolveValues(name);
    values.forEach((value) =>
      url.searchParams.append(values.length > 1 ? `${field}[]` : field, value)
    );
  });

  const response = await fetch(url, {
    headers: { Accept: "application/json" },
    signal
  }).catch(() => null);
  return response?.ok ? response.json() : null;
}
