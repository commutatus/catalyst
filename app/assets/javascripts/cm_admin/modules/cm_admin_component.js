window.cmSelect = function (element, options = {}) {
  const {
    url,
    queryData,
    onSuccess,
    onError,
    reinitializeSelect = true
  } = options;

  const el =
    typeof element === "string" ? document.querySelector(element) : element;
  if (!el || el.value === undefined) return;

  let settings = {
    plugins: ["dropdown_input"]
  };

  if (element.multiple) {
    settings.plugins.push("remove_button");
  } else {
    settings.allowEmptyOption = false;
    settings.placeholder = element.dataset.tomSelectPlaceholder;
    settings.plugins.push("clear_button");
  }

  if (url) {
    settings.valueField = "id";
    settings.labelField = "title";
    settings.searchField = "title";

    settings.onDropdownOpen = function () {
      if (this.optionsLoaded) return;
      const finalUrl = buildUrlWithQuery(url, queryData || {}, "");

      fetch(finalUrl)
        .then((response) => response.json())
        .then((data) => {
          if (onSuccess) onSuccess(data);
          this.addOptions(data);
          this.optionsLoaded = true;
          this.refreshOptions(false);
        })
        .catch((error) => {
          if (onError) onError(error);
          console.error("Error fetching select data:", error);
        });
    };

    settings.load = function (query, callback) {
      const finalUrl = buildUrlWithQuery(url, queryData || {}, query);

      fetch(finalUrl)
        .then((response) => response.json())
        .then((data) => {
          if (onSuccess) onSuccess(data);
          callback(data);
        })
        .catch((error) => {
          if (onError) onError(error);
          console.error("Error fetching select data:", error);
          callback();
        });
    };
  }

  if (!reinitializeSelect && el.tomselect) return;

  if (el.tomselect) {
    el.tomselect.destroy();
  }

  new TomSelect(el, settings);
};

function buildUrlWithQuery(url, queryData, searchQuery) {
  queryData ||= {};
  queryData["search"] = searchQuery;

  const queryParams = new URLSearchParams(queryData).toString();
  return `${url}?${queryParams}`;
}
