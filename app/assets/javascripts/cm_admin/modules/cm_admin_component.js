window.cmSelect = function (element, options = {}) {
  const {
    url,
    queryData,
    onSuccess,
    onError,
    reinitializeSelect = true,
    disableLocalSearch = false
  } = options;

  const el =
    typeof element === "string" ? document.querySelector(element) : element;
  if (!el || el.value === undefined) return;

  // Don't initialize Tom Select on readonly fields
  if (el.hasAttribute("readonly") || el.readOnly) {
    return;
  }

  let settings = {
    plugins: ["dropdown_input"]
  };

  // Dialogs and drawers render in the browser's top layer, so the dropdown
  // has to live inside them to stay visible.
  const modal = el.closest(".dialog");
  const offcanvas = el.closest(".drawer");
  if (modal) {
    settings.dropdownParent = modal;
  } else if (offcanvas) {
    settings.dropdownParent = offcanvas.querySelector(".drawer-body");
  } else {
    settings.dropdownParent = document.body;
  }

  if (el.multiple) {
    settings.plugins.push("remove_button");
  } else {
    settings.allowEmptyOption = false;
    settings.placeholder = el.dataset.tomSelectPlaceholder;
    settings.plugins.push("clear_button");
  }

  const enableDropdownSync = function () {
    if (this._cmDropdownSyncEnabled) return;
    this._cmDropdownSyncEnabled = true;

    this._cmDropdownSyncScheduled = false;
    this._cmDropdownSyncHandler = (e) => {
      if (!this.isOpen) return;

      if (
        e &&
        this.dropdown &&
        this.dropdown.parentNode &&
        this.dropdown.contains(e.target)
      ) {
        return;
      }

      if (this._cmDropdownSyncScheduled) return;
      this._cmDropdownSyncScheduled = true;
      requestAnimationFrame(() => {
        this._cmDropdownSyncScheduled = false;
        if (!this.isOpen) return;
        if (this._cmSyncFixedDropdownPosition)
          this._cmSyncFixedDropdownPosition();
        this.positionDropdown();
      });
    };

    window.addEventListener("resize", this._cmDropdownSyncHandler, {
      passive: true
    });
    window.addEventListener("scroll", this._cmDropdownSyncHandler, {
      passive: true,
      capture: true
    });
  };

  const disableDropdownSync = function () {
    if (!this._cmDropdownSyncEnabled) return;
    this._cmDropdownSyncEnabled = false;

    window.removeEventListener("resize", this._cmDropdownSyncHandler);
    window.removeEventListener("scroll", this._cmDropdownSyncHandler, true);
    this._cmDropdownSyncHandler = null;
    this._cmDropdownSyncScheduled = false;
  };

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

    if (disableLocalSearch) {
      settings.score = function () {
        return function () {
          return 1;
        };
      };
    }
  }

  const floatingWrapper = el.closest(".nested-tom-floating");

  const toggleFloatingLabel = function (instance) {
    if (!floatingWrapper) return;
    if (instance.getValue()?.length > 0) {
      floatingWrapper.classList.add("active");
    } else {
      floatingWrapper.classList.remove("active");
    }
  };

  const existingOnInitialize = settings.onInitialize;
  settings.onInitialize = function () {
    existingOnInitialize?.apply(this, arguments);
    const setFixedDropdownPosition = () => {
      if (!this.dropdown || !this.control) return;
      const rect = this.control.getBoundingClientRect();

      this.dropdown.style.position = "fixed";
      this.dropdown.style.left = `${rect.left}px`;
      this.dropdown.style.top = `${rect.bottom}px`;
      this.dropdown.style.width = `${rect.width}px`;
      this.dropdown.style.minWidth = el.dataset.dropdownMinWidth
        ? `${el.dataset.dropdownMinWidth}px`
        : "";
    };

    this._cmSyncFixedDropdownPosition = setFixedDropdownPosition;
    toggleFloatingLabel(this);
  };

  const existingOnChange = settings.onChange;
  settings.onChange = function () {
    existingOnChange?.apply(this, arguments);
    toggleFloatingLabel(this);
  };

  const existingOnFocus = settings.onFocus;
  settings.onFocus = function () {
    existingOnFocus?.apply(this, arguments);
    if (floatingWrapper) floatingWrapper.classList.add("active");
  };

  const existingOnBlur = settings.onBlur;
  settings.onBlur = function () {
    existingOnBlur?.apply(this, arguments);
    toggleFloatingLabel(this);
  };

  const existingOnDropdownOpen = settings.onDropdownOpen;
  settings.onDropdownOpen = function () {
    existingOnDropdownOpen?.apply(this, arguments);
    enableDropdownSync.call(this);
    if (this._cmSyncFixedDropdownPosition) this._cmSyncFixedDropdownPosition();
    requestAnimationFrame(() => {
      if (this._cmSyncFixedDropdownPosition)
        this._cmSyncFixedDropdownPosition();
      this.positionDropdown();
      requestAnimationFrame(() => {
        if (this._cmSyncFixedDropdownPosition)
          this._cmSyncFixedDropdownPosition();
        this.positionDropdown();
      });
    });
  };

  const existingOnDropdownClose = settings.onDropdownClose;
  settings.onDropdownClose = function () {
    existingOnDropdownClose?.apply(this, arguments);
    disableDropdownSync.call(this);
  };
  if (!reinitializeSelect && el.tomselect) return;

  if (el.tomselect) {
    el.tomselect.destroy();
  }

  const instance = new TomSelect(el, settings);

  const positionDropdown = instance.positionDropdown.bind(instance);
  instance.positionDropdown = () => {
    positionDropdown();
    if (instance.dropdown.style.display !== "none") {
      instance._cmSyncFixedDropdownPosition?.();
    }
  };
};

function buildUrlWithQuery(url, queryData, searchQuery) {
  queryData ||= {};
  queryData["search"] = searchQuery;

  const queryParams = new URLSearchParams(queryData).toString();
  return `${url}?${queryParams}`;
}
