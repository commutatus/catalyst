import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["cmHidden", "cmVisible", "cmFilter", "store", "cardView", "tableView", "tableBody", "cardViewToggle", "tableViewToggle", "canonicalStore", "cardContainer", "tableContainer", "addButton", "deleteButton"];
  static values = {
    url: String,
    paramPrefix: { type: String, default: "cm_pf" },
    currentView: { type: String, default: "card" }
  };

  connect() {
    $("select.select-2, select.select-2-ajax").off("select2:select.cm").on("select2:select.cm", function () {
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

    // Wire existing rows rendered by server for table_with_grid
    if (this.hasCanonicalStoreTarget) {
      // For table_with_grid, the views are already rendered by the server
      // We just need to set up synchronization between them
      this._initializeExistingRecords()
    } else {
      // Original logic for non-table_with_grid
      this.element.querySelectorAll(".nested-fields[data-row-key]").forEach(nf => {
        const key = nf.dataset.rowKey
        this._ensureUIRowsFor(key)
        this._hydrateUIFromCanon(key)
        this._wireUIInputs(key)
      })
    }

    // Cocoon lifecycle for table_with_grid
    this.element.addEventListener("cocoon:after-insert", (e) => {
      const insertedItem = e.detail.insertedItem
      if (this.hasCanonicalStoreTarget && insertedItem.closest('[data-fields-target="canonicalStore"]')) {
        // This is a new record added to canonical store
        setTimeout(() => {
          this._handleNewRecord(insertedItem)
        }, 50)
      }
    })

    this.element.addEventListener("cocoon:before-remove", (e) => {
      const itemToRemove = e.detail.item
      if (this.hasCanonicalStoreTarget) {
        this._handleRemoveRecord(itemToRemove)
      }
    })

    // Handle delete buttons in view records - delegate to canonical
    this.element.addEventListener('click', (e) => {
      const deleteButton = e.target.closest('[data-fields-target="deleteButton"]')
      if (deleteButton) {
        e.preventDefault()
        const viewRecord = deleteButton.closest('.nested-fields')
        const recordIndex = this._getRecordIndex(viewRecord)
        
        // Find corresponding canonical record and trigger its delete
        const canonicalRecords = this.canonicalStoreTarget.querySelectorAll('.nested-fields')
        if (canonicalRecords[recordIndex]) {
          const canonicalDeleteBtn = canonicalRecords[recordIndex].querySelector('.remove_fields')
          if (canonicalDeleteBtn) {
            canonicalDeleteBtn.click()
          }
        }
      }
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
    // console.log("onBeforeRemove", item)
  }

  // View switching methods for table_with_grid
  switchToCardView() {
    if (this.currentViewValue === "card") return
    
    this.currentViewValue = "card"
    this._updateViewToggleButtons()
    this._showCardView()
    this._hideTableView()
  }

  switchToTableView() {
    if (this.currentViewValue === "table") return
    
    this.currentViewValue = "table"
    this._updateViewToggleButtons()
    this._showTableView()
    this._hideCardView()
  }

  _updateViewToggleButtons() {
    if (this.hasCardViewToggleTarget && this.hasTableViewToggleTarget) {
      this.cardViewToggleTarget.classList.toggle("active", this.currentViewValue === "card")
      this.tableViewToggleTarget.classList.toggle("active", this.currentViewValue === "table")
    }
  }

  _showCardView() {
    if (this.hasCardViewTarget) {
      this.cardViewTarget.classList.remove("d-none")
    }
  }

  _hideCardView() {
    if (this.hasCardViewTarget) {
      this.cardViewTarget.classList.add("d-none")
    }
  }

  _showTableView() {
    if (this.hasTableViewTarget) {
      this.tableViewTarget.classList.remove("d-none")
    }
  }

  _hideTableView() {
    if (this.hasTableViewTarget) {
      this.tableViewTarget.classList.add("d-none")
    }
  }

  _handleNewRecord(canonicalRecord) {
    // When a new record is added to canonical store, create corresponding view records
    const formData = this._extractFormData(canonicalRecord)
    const recordIndex = Array.from(this.canonicalStoreTarget.children).indexOf(canonicalRecord)
    
    // Create card view record by making an AJAX request to render the partial
    this._createViewRecord('card', formData, recordIndex)
    
    // Create table view record
    this._createViewRecord('table', formData, recordIndex)
    
    // Set up data synchronization
    this._setupRecordSync(recordIndex)
  }

  _handleRemoveRecord(itemToRemove) {
    // Find the index of the record being removed
    let recordIndex = -1
    
    if (itemToRemove.closest('[data-fields-target="canonicalStore"]')) {
      // Removing from canonical store
      const canonicalRecords = Array.from(this.canonicalStoreTarget.children)
      recordIndex = canonicalRecords.indexOf(itemToRemove)
    } else {
      // Removing from a view - find corresponding canonical record
      recordIndex = this._getRecordIndex(itemToRemove)
    }
    
    if (recordIndex >= 0) {
      // Remove corresponding records from both views
      const cardRecords = this.cardContainerTarget?.children
      const tableRecords = this.tableContainerTarget?.children
      
      if (cardRecords && cardRecords[recordIndex]) {
        cardRecords[recordIndex].remove()
      }
      
      if (tableRecords && tableRecords[recordIndex]) {
        tableRecords[recordIndex].remove()
      }
    }
  }

  _extractFormData(record) {
    const inputs = record.querySelectorAll('input, select, textarea')
    const data = {}
    
    inputs.forEach(input => {
      if (input.name) {
        data[input.name] = input.value || ''
      }
    })
    
    return data
  }

  _getRecordId(record) {
    // Try to get a unique identifier for the record
    const idInput = record.querySelector('input[name*="[id]"]')
    if (idInput && idInput.value) {
      return idInput.value
    }
    
    // Check for data-record-id attribute
    if (record.dataset.recordId) {
      return record.dataset.recordId
    }
    
    // Fallback to using the record's position in the DOM
    const allRecords = Array.from(this.canonicalStoreTarget?.children || [])
    return allRecords.indexOf(record)
  }

  _generateRecordId() {
    return 'record_' + Date.now() + '_' + Math.random().toString(36).substr(2, 9)
  }

  _createViewRecord(viewType, formData, recordIndex) {
    // Create a simple placeholder record for the view
    // In a real implementation, you might want to make an AJAX call to render the proper partial
    
    if (viewType === 'card' && this.hasCardContainerTarget) {
      const cardRecord = this._createSimpleCardRecord(formData, recordIndex)
      this.cardContainerTarget.appendChild(cardRecord)
    } else if (viewType === 'table' && this.hasTableContainerTarget) {
      const tableRecord = this._createSimpleTableRecord(formData, recordIndex)
      this.tableContainerTarget.appendChild(tableRecord)
    }
  }

  _createSimpleCardRecord(formData, recordIndex) {
    const cardDiv = document.createElement('div')
    cardDiv.className = 'form-card nested-fields card-view-item'
    cardDiv.dataset.recordIndex = recordIndex
    
    cardDiv.innerHTML = `
      <div class="card-body">
        <div class="card-item">
          <div class="card-title-wrapper">
            <h6 class="card-title">New Record ${recordIndex + 1}</h6>
            <div class="card-actions">
              <div class="card-delete">
                <button type="button" class="fa-regular fa-trash-can btn-ghost" data-fields-target="deleteButton"></button>
              </div>
            </div>
          </div>
          <div class="card-fields">
            ${this._createFormFields(formData, recordIndex)}
          </div>
        </div>
      </div>
    `
    
    return cardDiv
  }

  _createSimpleTableRecord(formData, recordIndex) {
    const tr = document.createElement('tr')
    tr.className = 'nested-fields table-view-item'
    tr.dataset.recordIndex = recordIndex
    
    // Create table cells for each field
    Object.keys(formData).forEach(fieldName => {
      const td = document.createElement('td')
      td.innerHTML = `<input type="text" name="${fieldName}" value="${formData[fieldName] || ''}" class="form-control">`
      tr.appendChild(td)
    })
    
    // Add action cell
    const actionTd = document.createElement('td')
    actionTd.className = 'item-delete-cell'
    actionTd.innerHTML = `
      <div class="d-flex gap-2">
        <button type="button" class="fa-regular fa-trash-can btn-ghost" data-fields-target="deleteButton"></button>
      </div>
    `
    tr.appendChild(actionTd)
    
    return tr
  }

  _createFormFields(formData, recordIndex) {
    return Object.entries(formData).map(([fieldName, value]) => `
      <div class="form-field">
        <div class="field-label-wrapper">
          <label class="field-label">${fieldName.replace(/_/g, ' ').replace(/\b\w/g, l => l.toUpperCase())}</label>
        </div>
        <div class="field-input-wrapper">
          <input type="text" name="${fieldName}" value="${value || ''}" class="form-control">
        </div>
      </div>
    `).join('')
  }

  _setupRecordSync(recordIndex) {
    // Set up data synchronization between canonical store and view records
    const canonicalRecord = this.canonicalStoreTarget?.children[recordIndex]
    const cardRecord = this.cardContainerTarget?.children[recordIndex]
    const tableRecord = this.tableContainerTarget?.children[recordIndex]
    
    if (canonicalRecord) {
      const canonicalInputs = canonicalRecord.querySelectorAll('input, select, textarea')
      
      canonicalInputs.forEach(input => {
        input.addEventListener('input', (e) => {
          this._syncToViews(e.target, recordIndex)
        })
        input.addEventListener('change', (e) => {
          this._syncToViews(e.target, recordIndex)
        })
      })
    }
    
    // Set up reverse sync from views to canonical
    [cardRecord, tableRecord].forEach(viewRecord => {
      if (viewRecord) {
        const viewInputs = viewRecord.querySelectorAll('input, select, textarea')
        viewInputs.forEach(input => {
          input.addEventListener('input', (e) => {
            this._syncToCanonical(e.target, recordIndex)
          })
          input.addEventListener('change', (e) => {
            this._syncToCanonical(e.target, recordIndex)
          })
        })
      }
    })
  }

  _syncToViews(sourceInput, recordIndex) {
    const fieldName = sourceInput.name
    const value = sourceInput.value
    
    // Update corresponding inputs in both views
    const cardRecord = this.cardContainerTarget?.children[recordIndex]
    const tableRecord = this.tableContainerTarget?.children[recordIndex]
    
    [cardRecord, tableRecord].forEach(viewRecord => {
      if (viewRecord) {
        const targetInput = viewRecord.querySelector(`[name="${fieldName}"]`)
        if (targetInput && targetInput !== sourceInput) {
          targetInput.value = value
        }
      }
    })
  }

  _syncToCanonical(sourceInput, recordIndex) {
    const canonicalRecord = this.canonicalStoreTarget?.children[recordIndex]
    if (canonicalRecord) {
      const canonicalInput = canonicalRecord.querySelector(`[name="${sourceInput.name}"]`)
      if (canonicalInput && canonicalInput !== sourceInput) {
        canonicalInput.value = sourceInput.value
        canonicalInput.dispatchEvent(new Event('change', { bubbles: true }))
      }
    }
  }

  _initializeExistingRecords() {
    // Set up synchronization for existing records that were rendered by the server
    const canonicalRecords = this.canonicalStoreTarget?.children || []
    
    for (let i = 0; i < canonicalRecords.length; i++) {
      this._setupRecordSync(i)
    }
  }

  _getRecordIndex(record) {
    // Get the index of a record within its container
    if (record.dataset.recordIndex) {
      return parseInt(record.dataset.recordIndex)
    }
    
    // Find by position in parent
    const parent = record.parentElement
    return Array.from(parent.children).indexOf(record)
  }
}
