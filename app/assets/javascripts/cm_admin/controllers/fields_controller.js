import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible", "cmFilter", "store", "cardView", "tableView", "tableBody"];
  static values = {
    url: String,
    paramPrefix: { type: String, default: "cm_pf" }
  };

  connect() {
    console.log("Fields controller connected")
    console.log("Table target:", this.tableViewTarget)
    console.log("Card target:", this.cardViewTarget)
    $("select.select-2, select.select-2-ajax").on("select2:select", function () {
      let event = new Event("change", { bubbles: true });
      this.dispatchEvent(event);
    });
    
    this.cmFilterTargets.forEach(filterField => {
      if (filterField.value) {
        this.updateUrlParams(filterField);
      }
    });

    this.cmVisibleTargets.forEach((visibleField) => {
      this.hideCmElement(visibleField);
    });

    const hideFields = this.element.querySelectorAll(
      '[data-action*="->fields#hide"]'
    );
    hideFields.forEach((field) => {
      this.hide({ target: field });
    });

    const showFields = this.element.querySelectorAll(
      '[data-action*="->fields#show"]'
    );
    showFields.forEach((field) => {
      this.show({ target: field });
    });
    debugger
    this.rows = new Map() // key -> {card, table}

    this._afterInsert = (e, insertedItem) => { this.onAfterInsert(insertedItem) }
    this._beforeRemove = (e, item) => { this.onBeforeRemove(item) }

    // listen with jQuery because cocoon triggers jQuery events
    $(this.element).on("cocoon:after-insert", this._afterInsert)
    $(this.element).on("cocoon:before-remove", this._beforeRemove)

    // Wire existing rows rendered by server
    this.element.querySelectorAll(".nested-fields[data-row-key]").forEach(nf => {
      const key = nf.dataset.rowKey
      this._ensureUIRowsFor(key)
      this._hydrateUIFromCanon(key)
      this._wireUIInputs(key)
    })

    // Cocoon lifecycle
    this.element.addEventListener("cocoon:after-insert", (e) => {
      debugger
      const nf = e.detail.insertedItem
      const key = nf.dataset.rowKey || this._extractKeyFrom(nf)
      this._ensureUIRowsFor(key)
      this._hydrateUIFromCanon(key)
      this._wireUIInputs(key)
    })

    this.element.addEventListener("cocoon:before-remove", (e) => {
      const nf = e.detail.item
      const key = nf.dataset.rowKey || this._extractKeyFrom(nf)
      this._removeUIRows(key)
    })
  }

  hide(event) {
    this.toggle(event, "hide");
  }

  show(event) {
    this.toggle(event, "show");
  }

  toggle(event, method) {
    if (!event) {
      return;
    }

    const inputElement = event.target;
    let targetIds, targetElements;
    if (method === "show") {
      targetIds = inputElement.dataset.cmVisibleId.split(" ");
      targetElements = this.cmVisibleTargets;
    } else {
      targetIds = inputElement.dataset.cmHiddenId.split(" ");
      targetElements = this.cmHiddenTargets;
    }
    if (!targetIds) return;

    const toggleValue = inputElement.dataset.cmToggleValue;
    const toggleValues = JSON.parse(
      inputElement.dataset.cmToggleValues || "{}"
    );

    const targetFields = targetElements.filter((targetElement) =>
      targetIds.includes(targetElement.dataset.cmId)
    );

    if (!targetFields || targetFields.length === 0) return;

    const isCheckbox = inputElement.type === "checkbox";

    targetFields.forEach((targetField) => {
      const valueToMatch =
        toggleValues[targetField.dataset.cmId] || toggleValue;
      let isMatch = null;
      if (isCheckbox) {
        isMatch = inputElement.checked;
      } else {
        isMatch = valueToMatch === inputElement.value;
      }
      const showElement = method === "show" ? isMatch : !isMatch;
      this.handleElementToggle(targetField, showElement);
    });
  }

  handleElementToggle(element, showElement) {
    if (showElement) {
      this.showCmElement(element);
      this.updateRequiredStatus(element, true);
    } else {
      this.hideCmElement(element);
      this.updateRequiredStatus(element, false);
    }
  }

  hideCmElement(element) {
    const hideClass = element.dataset.toggleCmClass || "row";
    element.closest(`.${hideClass}`)?.classList?.add("hidden");
  }

  showCmElement(element) {
    const showClass = element.dataset.toggleCmClass || "row";
    element.closest(`.${showClass}`)?.classList?.remove("hidden");
  }

  updateRequiredStatus(element, isVisible) {
    const input = element.querySelector('input, select, textarea') || element;
    const shouldBeRequired = isVisible && input.dataset.cmRequired === 'true';
    const row = element.closest('.row');
    const label = row ? row.querySelector('label') : null;
    if (shouldBeRequired) {
      input.setAttribute('required', 'required');
      input.classList.add('required');
      if (label) {
        label.classList.add('required-label');
      }
    } else {
      input.removeAttribute('required');
      input.classList.remove('required');
      if (label) {
        label.classList.remove('required-label');
      }
    }
  }
  
  filter(event) {
    const sourceField = event.target;
    this.updateUrlParams(sourceField);
    const dependentFields = this.getDependentFields(sourceField);
    
    if (dependentFields.length > 0) {
      dependentFields.forEach(field => {
        this.updateDependentField(field, sourceField);
      });
    }
  }
  
  getDependentFields(sourceField) {
    const sourceId = sourceField.dataset.cmId || sourceField.id;
    
    return this.cmFilterTargets.filter(target => {
      const hasDependency = target.dataset.cmDependsOn && 
                           target.dataset.cmDependsOn.split(' ').includes(sourceId);
      
      if (target === sourceField) {
        return false;
      }
      
      return hasDependency;
    });
  }
  
  updateUrlParams(field) {
    const value = field.value;
    
    let baseName = field.dataset.cmId || field.id || field.getAttribute('name');    
    if (baseName && baseName.includes('[')) {
      const match = baseName.match(/\[(.*?)\]/);
      if (match && match[1]) {
        baseName = match[1];
      } else {
        baseName = baseName.split('[')[0];
      }
    }    
    const paramName = `${this.paramPrefixValue}[${baseName}]`;
    
    const url = new URL(window.location.href);
    if (value) {
      url.searchParams.set(paramName, value);
    } else {
      url.searchParams.delete(paramName);
    }
    
    window.history.replaceState({}, '', url);
  }
  
  updateDependentField(field, sourceField) {
    const helperMethod = field.dataset.cmHelperMethod;
    if (!helperMethod) return;
    
    const targetUrl = field.dataset.targetUrl;
    let url;
    
    if (targetUrl) {
      url = new URL(targetUrl, window.location.origin);
    } else {
      url = new URL( window.cmAdminConfig.mountPath + '/requests/options', window.location.origin);
    }
    
    const currentParams = new URLSearchParams(window.location.search);
    for (const [key, value] of currentParams.entries()) {
      url.searchParams.set(key, value);
    }
    
    const sourceId = sourceField.dataset.cmId || sourceField.id;
    const sourceValue = sourceField.value;
    if (sourceId && sourceValue) {
      url.searchParams.set('parent_field', sourceId);
      url.searchParams.set('parent_value', sourceValue);
    }
    
    fetch(url, {
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-CM-Helper-Method': helperMethod
      }
    })
    .then(response => {
      if (!response.ok) {
        throw new Error(`Server returned ${response.status}: ${response.statusText}`);
      }
      const contentType = response.headers.get('content-type');
      if (contentType && contentType.includes('application/json')) {
        return response.json();
      } else {
        console.warn(`Response is not JSON: ${contentType}`);
        throw new Error('Invalid response format - expected JSON');
      }
    })
    .then(data => {
      this.populateOptions(field, data);
    })
    .catch(error => {
      console.error(`Error updating ${field.id}:`, error);
      field.innerHTML = '';
      const placeholderOption = document.createElement('option');
      placeholderOption.value = '';
      placeholderOption.textContent = 'Error loading options';
      field.appendChild(placeholderOption);
    });
  }
  
  populateOptions(field, options) {
    const placeholderOption = field.querySelector('option[value=""]');
    field.innerHTML = '';
    
    if (placeholderOption) {
      field.appendChild(placeholderOption);
    }
    
    if (Array.isArray(options)) {
      options.forEach(option => {
        let text, value;
        
        if (Array.isArray(option)) {
          [text, value] = option;
        } else if (typeof option === 'object' && option !== null) {
          text = option.text || option.name || option.label;
          value = option.value || option.id;
        } else {
          text = option;
          value = option;
        }
        
        const optionElement = document.createElement('option');
        optionElement.value = value;
        optionElement.textContent = text;
        field.appendChild(optionElement);
      });
    } else {
      console.error(`Options for ${field.id} is not an array:`, options);
    }    
    $(field).trigger('change');
  }

  deleteFromUI(e) {
    const key = e.target.closest("[data-row-key]")?.dataset.rowKey
    if (!key) return
    // Find the cocoon remove link inside the canonical block
    const canon = this._canonFor(key)
    const removeLink = canon?.querySelector(".remove_fields, [data-association] a.remove")
    if (removeLink) removeLink.click()
  }

  // ===== helpers =====
  _ensureUIRowsFor(key) {
    debugger
    if (this.rows.has(key)) return
    const card = this._clone("#tpl-card-row")
    const table = this._clone("#tpl-table-row")
    card.dataset.rowKey = table.dataset.rowKey = key
    this.cardViewTarget.appendChild(card)
    this.tableBodyTarget.appendChild(table)
    this.rows.set(key, { card, table })
  }

  _removeUIRows(key) {
    const row = this.rows.get(key)
    if (!row) return
    row.card.remove()
    row.table.remove()
    this.rows.delete(key)
  }

  _hydrateUIFromCanon(key) {
    ;["qty","length","width"].forEach(attr => {
      const val = this._canonInput(key, attr)?.value || ""
      this._uiInputs(key, attr).forEach(el => { el.value = val })
    })
  }

  _wireUIInputs(key) {
    ;["qty","length","width"].forEach(attr => {
      this._uiInputs(key, attr).forEach(el => {
        el.dataset.mirrorKey = `${key}::${attr}`
        el.addEventListener("input", (e) => {
          // write to canonical
          const canon = this._canonInput(key, attr)
          if (canon) canon.value = e.target.value
          // mirror to twin field
          this._uiInputs(key, attr).forEach(o => { if (o !== e.target) o.value = e.target.value })
        })
      })
    })
  }

  _uiInputs(key, attr) {
    return this.element.querySelectorAll(
      `[data-row-key="${key}"] [data-mirror-key="${key}::${attr}"], ` +
      `[data-row-key="${key}"] input[data-mirror-key=""][placeholder="${attr}"]`
    )
  }

  _canonFor(key) {
    return this.element.querySelector(`.nested-fields[data-row-key="${key}"]`)
  }

  _canonInput(key, attr) {
    return this.element.querySelector(`#canon-${key}-${attr}`)
  }

  _clone(selector) {
    const tpl = document.querySelector(selector)
    return tpl.content.firstElementChild.cloneNode(true)
  }

  _extractKeyFrom(nf) {
    // Fallback parser: pull the dynamic index from any input name like order[panels_attributes][TOKEN][attr]
    const any = nf.querySelector("input[name*='[panels_attributes]']")
    const m = any?.name.match(/\[panels_attributes]\[([^\]]+)]/)
    return m ? m[1] : crypto.randomUUID()
  }

  onAfterInsert(insertedItem) {
    // insertedItem is the .nested-fields element cocoon added
    // ...mirror/setup your UI here...
    debugger
  }

  onBeforeRemove(item) {
    // ...tear down UI / mirror...
  }
}
