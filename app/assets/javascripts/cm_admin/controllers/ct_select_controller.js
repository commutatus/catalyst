import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["select"];
  static values = {
    optionsUrl: String,
    placeholder: String,
    multiple: Boolean,
    renderFn: String,
    clearable: { type: Boolean, default: true },
  };

  connect() {
    this._build();
  }

  disconnect() {
    this._teardown();
  }

  // ─── Public API (compatible with existing fields_controller.js) ───────────

  populateOptions(options) {
    if (!Array.isArray(options)) return;

    const select = this._nativeSelect();
    if (!select) return;

    const currentValues = this._currentValues();
    select.innerHTML = "";

    if (this._placeholder()) {
      const blank = document.createElement("option");
      blank.value = "";
      blank.textContent = this._placeholder();
      select.appendChild(blank);
    }

    options.forEach((opt) => {
      const { value, text } = this._normalizeOption(opt);
      if (value == null || text == null) return;
      const option = document.createElement("option");
      option.value = value;
      option.textContent = text;
      if (currentValues.includes(String(value))) option.selected = true;
      select.appendChild(option);
    });

    this._syncFromNative();
    this._renderList();
  }

  clearSelectValue(triggerChange = true) {
    const select = this._nativeSelect();
    if (!select) return;
    select.value = "";
    Array.from(select.options).forEach((o) => (o.selected = false));
    this._syncFromNative();
    this._renderList();
    if (triggerChange)
      select.dispatchEvent(new Event("change", { bubbles: true }));
  }

  // ─── Build / Teardown ─────────────────────────────────────────────────────

  _build() {
    const select = this._nativeSelect();
    if (!select) return;
    if (select.hasAttribute("readonly") || select.readOnly) return;

    select.style.display = "none";
    this._isMultiple =
      select.multiple || (this.hasMultipleValue && this.multipleValue);

    this._wrapper = document.createElement("div");
    this._wrapper.className = "ct-select-wrapper";

    this._trigger = document.createElement("div");
    this._trigger.className = "ct-select-trigger";
    this._trigger.setAttribute("tabindex", "0");

    this._displayText = document.createElement("span");
    this._displayText.className = "ct-select-display";

    this._triggerChips = document.createElement("div");
    this._triggerChips.className = "ct-select-trigger-chips hidden";

    this._clearable = this.clearableValue;

    this._clearBtn = document.createElement("button");
    this._clearBtn.type = "button";
    this._clearBtn.className = "ct-select-clear hidden";
    this._clearBtn.innerHTML = "&times;";
    this._clearBtn.setAttribute("tabindex", "-1");

    this._chevron = document.createElement("span");
    this._chevron.className = "ct-select-chevron";
    this._chevron.innerHTML =
      '<svg width="12" height="12" viewBox="0 0 12 12" fill="none"><path d="M2 4L6 8L10 4" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>';

    if (this._isMultiple) {
      this._trigger.appendChild(this._triggerChips);
      this._trigger.appendChild(this._displayText);
    } else {
      this._trigger.appendChild(this._displayText);
    }
    this._trigger.appendChild(this._clearBtn);
    this._trigger.appendChild(this._chevron);

    this._dropdown = document.createElement("div");
    this._dropdown.className = "ct-select-dropdown hidden";

    this._searchInput = document.createElement("input");
    this._searchInput.className = "ct-select-search";
    this._searchInput.placeholder = "Search...";
    this._searchInput.setAttribute("autocomplete", "off");

    this._listArea = document.createElement("div");
    this._listArea.className = "ct-select-list";

    this._dropdown.appendChild(this._searchInput);
    this._dropdown.appendChild(this._listArea);

    this._wrapper.appendChild(this._trigger);
    document.body.appendChild(this._dropdown);
    select.insertAdjacentElement("afterend", this._wrapper);

    if (this.hasOptionsUrlValue && this.optionsUrlValue) {
      this._optionsLoaded = false;
    } else {
      this._optionsLoaded = true;
    }
    // Always render initial options from native select
    this._renderList();

    this._syncFromNative();
    this._bindEvents();
  }

  _teardown() {
    this._closeDropdown();
    if (this._debounceTimer) clearTimeout(this._debounceTimer);
    this._disconnectSentinel();
    if (this._wrapper) this._wrapper.remove();
    if (this._dropdown && this._dropdown.parentNode === document.body)
      this._dropdown.remove();
    const select = this._nativeSelect();
    if (select) select.style.display = "";
    document.removeEventListener("click", this._outsideClickHandler);
  }

  // ─── Rendering ────────────────────────────────────────────────────────────

  _debounceRender(query) {
    if (this._debounceTimer) clearTimeout(this._debounceTimer);
    this._debounceTimer = setTimeout(() => {
      this._currentQuery = query;
      this._renderList(query);
      this._highlightIndex = -1;
    }, 150);
  }

  _renderList(query = "") {
    this._currentQuery = query;
    this._lazyPage = 0;
    this._listArea.innerHTML = "";
    this._visibleItems = [];
    this._disconnectSentinel();

    const select = this._nativeSelect();
    if (!select) return;

    this._filteredOptions = Array.from(select.options).filter((o) => {
      if (o.value === "" && this._placeholder()) return false;
      if (!query) return true;
      return o.text.toLowerCase().includes(query.toLowerCase());
    });

    if (this._filteredOptions.length === 0 && query) {
      const noResults = document.createElement("div");
      noResults.className = "ct-select-no-results";
      noResults.textContent = "No results found";
      this._listArea.appendChild(noResults);
      return;
    }

    this._appendPage();
  }

  _appendPage() {
    const pageSize = 100;
    const start = this._lazyPage * pageSize;
    const slice = this._filteredOptions.slice(start, start + pageSize);
    const q = this._currentQuery || "";

    for (const opt of slice) {
      const item = document.createElement("div");
      item.className = "ct-select-item";
      item.dataset.value = opt.value;

      if (this._isMultiple) {
        const checkbox = document.createElement("input");
        checkbox.type = "checkbox";
        checkbox.className = "form-check-input m-0 pointer";
        checkbox.checked = opt.selected;
        checkbox.setAttribute("tabindex", "-1");
        item.appendChild(checkbox);
        item.appendChild(this._buildItemContent(opt, q));
        if (opt.selected) item.classList.add("selected");
      } else {
        item.appendChild(this._buildItemContent(opt, q));
        if (opt.selected) item.classList.add("selected");
      }

      this._listArea.appendChild(item);
      this._visibleItems.push(item);
    }

    this._lazyPage++;

    if (this._lazyPage * pageSize < this._filteredOptions.length) {
      this._attachSentinel();
    }
  }

  _attachSentinel() {
    this._disconnectSentinel();

    this._sentinel = document.createElement("div");
    this._sentinel.className = "ct-select-sentinel";
    this._listArea.appendChild(this._sentinel);

    this._sentinelObserver = new IntersectionObserver(
      (entries) => {
        if (entries[0].isIntersecting) {
          this._disconnectSentinel();
          this._appendPage();
        }
      },
      { root: this._listArea, threshold: 0 },
    );
    this._sentinelObserver.observe(this._sentinel);
  }

  _disconnectSentinel() {
    if (this._sentinelObserver) {
      this._sentinelObserver.disconnect();
      this._sentinelObserver = null;
    }
    if (this._sentinel && this._sentinel.parentNode) {
      this._sentinel.remove();
      this._sentinel = null;
    }
  }

  _handleListKeydown(e) {
    const items = this._visibleItems || [];
    if (items.length === 0) return;

    switch (e.key) {
      case "ArrowDown":
        e.preventDefault();
        if (
          this._highlightIndex === items.length - 1 &&
          this._filteredOptions &&
          this._lazyPage * 100 < this._filteredOptions.length
        ) {
          this._disconnectSentinel();
          this._appendPage();
        }
        this._highlightIndex = Math.min(
          this._highlightIndex + 1,
          (this._visibleItems || []).length - 1,
        );
        this._updateHighlight(this._visibleItems || []);
        break;
      case "ArrowUp":
        e.preventDefault();
        this._highlightIndex = Math.max(this._highlightIndex - 1, 0);
        this._updateHighlight(items);
        break;
      case "Enter":
        e.preventDefault();
        if (this._highlightIndex >= 0 && items[this._highlightIndex]) {
          this._selectItem(items[this._highlightIndex].dataset.value);
        }
        break;
      case "Escape":
        e.preventDefault();
        this._closeDropdown();
        this._trigger.focus();
        break;
    }
  }

  _updateHighlight(items) {
    items.forEach((item, index) => {
      item.classList.toggle("highlighted", index === this._highlightIndex);
    });
    if (this._highlightIndex >= 0 && items[this._highlightIndex]) {
      items[this._highlightIndex].scrollIntoView({ block: "nearest" });
    }
  }

  _renderTrigger() {
    const select = this._nativeSelect();
    if (!select) return;

    const selected = Array.from(select.options).filter(
      (o) => o.selected && o.value !== "",
    );

    if (this._isMultiple) {
      this._renderTriggerChips(selected);
      return;
    }

    if (selected.length === 0) {
      this._displayText.textContent = this._placeholder() || "";
      this._displayText.classList.add("ct-select-placeholder");
      this._clearBtn.classList.add("hidden");
    } else {
      this._displayText.textContent = selected[0].text;
      this._displayText.classList.remove("ct-select-placeholder");
      if (this._clearable) this._clearBtn.classList.remove("hidden");
    }
  }

  _renderTriggerChips(selected) {
    this._triggerChips.innerHTML = "";

    if (selected.length === 0) {
      this._triggerChips.classList.add("hidden");
      this._displayText.textContent = this._placeholder() || "";
      this._displayText.classList.add("ct-select-placeholder");
      this._clearBtn.classList.add("hidden");
      return;
    }

    this._triggerChips.classList.remove("hidden");
    this._displayText.textContent = "";
    this._displayText.classList.remove("ct-select-placeholder");
    if (this._clearable) this._clearBtn.classList.remove("hidden");

    selected.forEach((opt) => {
      const chip = document.createElement("div");
      chip.className = "ct-select-chip";

      const label = document.createElement("span");
      label.textContent = opt.text;

      chip.appendChild(label);

      if (this._clearable) {
        const remove = document.createElement("span");
        remove.className = "ct-select-chip-remove";
        remove.innerHTML = "&times;";
        remove.addEventListener("click", (e) => {
          e.stopPropagation();
          opt.selected = false;
          this._syncFromNative();
          this._renderList(this._searchInput?.value || "");
          const select = this._nativeSelect();
          if (select)
            select.dispatchEvent(new Event("change", { bubbles: true }));
        });
        chip.appendChild(remove);
      }

      this._triggerChips.appendChild(chip);
    });
  }

  // ─── Events ───────────────────────────────────────────────────────────────

  _bindEvents() {
    this._trigger.addEventListener("click", (e) => {
      if (e.target === this._clearBtn) return;
      this._toggleDropdown();
    });

    this._trigger.addEventListener("keydown", (e) => {
      if (e.key === "Enter" || e.key === " ") {
        e.preventDefault();
        this._toggleDropdown();
      }
      if (e.key === "Escape") this._closeDropdown();
    });

    this._clearBtn.addEventListener("click", (e) => {
      e.stopPropagation();
      this.clearSelectValue();
    });

    this._searchInput.addEventListener("input", () => {
      this._debounceRender(this._searchInput.value);
    });

    this._searchInput.addEventListener("keydown", (e) => {
      this._handleListKeydown(e);
    });

    this._listArea.addEventListener("click", (e) => {
      const item = e.target.closest(".ct-select-item");
      if (!item) return;
      e.stopPropagation();
      this._selectItem(item.dataset.value);
    });

    this._outsideClickHandler = (e) => {
      if (
        !this._wrapper.contains(e.target) &&
        !this._dropdown.contains(e.target)
      )
        this._closeDropdown();
    };
    document.addEventListener("click", this._outsideClickHandler);
  }

  _toggleDropdown() {
    this._dropdown.classList.contains("hidden")
      ? this._openDropdown()
      : this._closeDropdown();
  }

  _openDropdown() {
    if (!this._optionsLoaded) this._fetchOptions();

    this._searchInput.value = "";
    this._highlightIndex = -1;
    this._currentQuery = "";
    this._renderList();

    this._dropdown.classList.remove("hidden");
    this._wrapper.classList.add("open");
    this._positionDropdown();

    this._scrollResizeHandler = () => {
      if (this._dropdown.classList.contains("hidden")) return;
      this._positionDropdown();
    };
    window.addEventListener("scroll", this._scrollResizeHandler, {
      passive: true,
      capture: true,
    });
    window.addEventListener("resize", this._scrollResizeHandler, {
      passive: true,
    });

    this._searchInput.focus();
  }

  _closeDropdown() {
    this._disconnectSentinel();
    this._dropdown.classList.add("hidden");
    this._wrapper.classList.remove("open");
    if (this._scrollResizeHandler) {
      window.removeEventListener("scroll", this._scrollResizeHandler, true);
      window.removeEventListener("resize", this._scrollResizeHandler);
      this._scrollResizeHandler = null;
    }
  }

  _positionDropdown() {
    const rect = this._trigger.getBoundingClientRect();
    const dropdownHeight = this._dropdown.offsetHeight || 300;
    const spaceBelow = window.innerHeight - rect.bottom;
    const spaceAbove = rect.top;
    const openUpward = spaceBelow < dropdownHeight && spaceAbove > spaceBelow;

    this._dropdown.style.position = "fixed";
    this._dropdown.style.width = `${rect.width}px`;
    this._dropdown.style.left = `${rect.left}px`;
    if (openUpward) {
      this._dropdown.style.top = "";
      this._dropdown.style.bottom = `${window.innerHeight - rect.top}px`;
    } else {
      this._dropdown.style.bottom = "";
      this._dropdown.style.top = `${rect.bottom + 4}px`;
    }
  }

  _selectItem(value) {
    const select = this._nativeSelect();
    if (!select) return;

    if (this._isMultiple) {
      const opt = Array.from(select.options).find((o) => o.value === value);
      if (opt) opt.selected = !opt.selected;
      this._syncFromNative();
      this._renderList(this._searchInput.value);
      select.dispatchEvent(new Event("change", { bubbles: true }));
    } else {
      Array.from(select.options).forEach(
        (o) => (o.selected = o.value === value),
      );
      this._syncFromNative();
      this._closeDropdown();
      select.dispatchEvent(new Event("change", { bubbles: true }));
    }
  }

  _syncFromNative() {
    this._renderTrigger();
  }

  // ─── Rich item rendering ──────────────────────────────────────────────────

  _buildItemContent(opt, query = "") {
    const customFn =
      this.hasRenderFnValue && this.renderFnValue && window[this.renderFnValue];
    if (customFn) {
      const wrapper = document.createElement("div");
      wrapper.className = "ct-select-item-content";
      const optionData = {
        value: opt.value,
        text: opt.text,
        ...opt.dataset,
      };
      wrapper.innerHTML = customFn(optionData); // renderFn is always a developer-defined window.* function; ensure it sanitizes user data
      return wrapper;
    }

    const avatar = opt.dataset.avatar;
    const icon = opt.dataset.icon;
    const subtitle = opt.dataset.subtitle;
    const badge = opt.dataset.badge;
    const badgeColor = opt.dataset.badgeColor || "grey";

    if (!avatar && !icon && !subtitle && !badge) {
      const simple = document.createElement("span");
      simple.className = "ct-select-item-content";
      const escaped = opt.text
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;");
      simple.innerHTML = this._highlightText(escaped, query);
      return simple;
    }

    const wrapper = document.createElement("div");
    wrapper.className = "ct-select-item-content ct-select-item-content--rich";

    if (avatar) {
      const img = document.createElement("img");
      img.src = avatar;
      img.alt = opt.text;
      img.className = "ct-select-item-avatar";
      wrapper.appendChild(img);
    } else if (icon) {
      const ic = document.createElement("i");
      ic.className = `ct-select-item-icon ${icon}`;
      wrapper.appendChild(ic);
    }

    const textBlock = document.createElement("div");
    textBlock.className = "ct-select-item-text";

    const label = document.createElement("span");
    label.className = "ct-select-item-label";
    const escapedLabel = opt.text
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
    label.innerHTML = this._highlightText(escapedLabel, query);
    textBlock.appendChild(label);

    if (subtitle) {
      const sub = document.createElement("span");
      sub.className = "ct-select-item-subtitle";
      sub.textContent = subtitle;
      textBlock.appendChild(sub);
    }

    wrapper.appendChild(textBlock);

    if (badge) {
      const b = document.createElement("span");
      b.className = `ct-select-item-badge ct-select-item-badge--${badgeColor}`;
      b.textContent = badge;
      wrapper.appendChild(b);
    }

    return wrapper;
  }

  _highlightText(text, query) {
    if (!query) return text;
    const lowerText = text.toLowerCase();
    const lowerQuery = query.toLowerCase();

    let result = "";
    let lastIndex = 0;
    let index = lowerText.indexOf(lowerQuery, lastIndex);

    while (index !== -1) {
      result +=
        text.slice(lastIndex, index) +
        '<span class="ct-select-highlight">' +
        text.slice(index, index + query.length) +
        "</span>";
      lastIndex = index + query.length;
      index = lowerText.indexOf(lowerQuery, lastIndex);
    }

    result += text.slice(lastIndex);
    return result;
  }

  // ─── Remote fetch ─────────────────────────────────────────────────────────

  _fetchOptions() {
    const url = this.optionsUrlValue;
    if (!url || this._fetchPending) return;

    this._fetchPending = true;
    fetch(url, { headers: { Accept: "application/json" } })
      .then((r) => r.json())
      .then((data) => {
        this.populateOptions(data);
        this._optionsLoaded = true;
      })
      .catch((err) => console.error("[ct-select] fetch error:", err))
      .finally(() => {
        this._fetchPending = false;
      });
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  _nativeSelect() {
    return this.element.tagName === "SELECT"
      ? this.element
      : this.element.querySelector("select");
  }

  _placeholder() {
    const select = this._nativeSelect();
    const blankOpt =
      select && Array.from(select.options).find((o) => o.value === "");
    return (
      (this.hasPlaceholderValue && this.placeholderValue) ||
      blankOpt?.text ||
      null
    );
  }

  _currentValues() {
    const select = this._nativeSelect();
    if (!select) return [];
    return Array.from(select.options)
      .filter((o) => o.selected)
      .map((o) => String(o.value));
  }

  _normalizeOption(opt) {
    if (Array.isArray(opt)) return { text: opt[0], value: opt[1] };
    if (typeof opt === "object" && opt !== null) {
      return {
        text: opt.text || opt.name || opt.label || opt.title,
        value: opt.value ?? opt.id,
      };
    }
    return { text: String(opt), value: String(opt) };
  }
}
