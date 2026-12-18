import { Controller } from "@hotwired/stimulus";

import { initializeComponents } from "catalyst/modules/initialize_components";

const ROW_SELECTOR = '[data-section="draggable"]';
const BODY_SELECTOR = '[data-section="nested-form-body"]';
const FOCUSABLE_FIELD =
  "input:not([type='hidden']):not([disabled]), select:not([disabled]), textarea:not([disabled])";
const ANIMATION_MS = 200;

// Fires ct-nested-forms:initialized|added|removed|cloned for host apps that
// hook into those moments.
export default class extends Controller {
  static targets = ["template", "container", "wrapper"];
  static values = {
    wrapperClass: { type: String, default: "nested-fields" },
    animate: { type: Boolean, default: true },
    association: { type: String },
    insertionNode: { type: String },
    insertionMethod: { type: String, default: "append" },
  };

  connect() {
    this.initializeSortable();
    this.refresh();
    this.dispatch("initialized", { detail: { wrapper: this.element } });
  }

  disconnect() {
    this.sortable?.destroy();
    this.sortable = null;
  }

  add(event) {
    event.preventDefault();

    const templateElement = this.templateTarget.content.firstElementChild;
    const wrapper = templateElement.cloneNode(true);

    const timestamp = new Date().getTime();
    // eslint-disable-next-line no-unsanitized/property -- content is the element's own cloned <template> markup, not external input
    wrapper.innerHTML = wrapper.innerHTML.replace(/NEW_RECORD/g, timestamp);

    wrapper.querySelectorAll("[id], [name], [for]").forEach((element) => {
      if (element.id) element.id = element.id.replace(/NEW_RECORD/g, timestamp);
      if (element.name)
        element.name = element.name.replace(/NEW_RECORD/g, timestamp);
      if (element.htmlFor)
        element.htmlFor = element.htmlFor.replace(/NEW_RECORD/g, timestamp);
    });

    const insertionNode = this.bodyElement;
    if (!insertionNode) {
      console.error(
        "ct-nested-forms: Insertion node not found. insertionNodeValue:",
        this.insertionNodeValue,
      );
      return;
    }

    if (this.insertionMethodValue === "append") {
      insertionNode.appendChild(wrapper);
    } else {
      insertionNode.insertBefore(wrapper, insertionNode.firstChild);
    }

    if (this.animateValue) {
      wrapper.style.opacity = "0";
      wrapper.style.transform = "translateY(-10px)";
      requestAnimationFrame(() => {
        wrapper.style.transition = "all 0.1s ease-out";
        wrapper.style.opacity = "1";
        wrapper.style.transform = "translateY(0)";
        wrapper.addEventListener(
          "transitionend",
          () => {
            wrapper.style.transition = "";
            wrapper.style.opacity = "";
            wrapper.style.transform = "";
          },
          { once: true },
        );
      });
    }

    initializeComponents();
    this.refresh();

    wrapper.querySelector(FOCUSABLE_FIELD)?.focus();

    this.dispatch("added", { detail: { wrapper } });
  }

  remove(event) {
    event.preventDefault();

    const wrapper =
      event.target.closest(ROW_SELECTOR) ||
      event.target.closest(`.${this.wrapperClassValue}`);
    if (!wrapper) {
      console.warn("ct-nested-forms: No wrapper found for remove action");
      return;
    }

    const destroyField = this.destroyFieldFor(wrapper);
    const idField = this.ownElement(wrapper, 'input[name*="[id]"]');
    const markForDestroy = Boolean(destroyField && idField?.value);

    if (markForDestroy) {
      destroyField.value = "1";
      destroyField.setAttribute("value", "1");
      if (destroyField.type === "checkbox") destroyField.checked = true;
      destroyField.disabled = false;
    } else {
      // The row stays in the form until its fade-out ends; a submit in that
      // window must not send it.
      wrapper.querySelectorAll("input, select, textarea").forEach((field) => {
        field.disabled = true;
      });
    }

    const finish = () => {
      if (markForDestroy) {
        wrapper.style.display = "none";
      } else {
        wrapper.remove();
      }
      this.refresh();
      this.dispatch("removed", { detail: { wrapper } });
    };

    if (this.animateValue) {
      wrapper.style.transition = "all 0.2s ease-out";
      wrapper.style.opacity = "0";
      wrapper.style.transform = "translateY(-10px)";
      setTimeout(finish, ANIMATION_MS);
    } else {
      finish();
    }
  }

  clone(event) {
    event.preventDefault();

    const wrapper =
      event.target.closest(ROW_SELECTOR) ||
      event.target.closest(`.${this.wrapperClassValue}`);
    if (!wrapper) return;

    const clone = wrapper.cloneNode(true);

    clone.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.type === "checkbox" || field.type === "radio") {
        field.checked = false;
      } else if (field.type !== "hidden") {
        field.value = "";
      }
    });

    // The copy is a new record: drop the source row's id and destroy flag.
    clone.querySelectorAll('input[name*="[id]"]').forEach((field) => {
      field.remove();
    });
    const destroyField = clone.querySelector('input[name*="_destroy"]');
    if (destroyField) {
      destroyField.value = "false";
    }

    const timestamp = new Date().getTime();
    clone.querySelectorAll("[id], [name], [for]").forEach((field) => {
      if (field.id) {
        field.id = field.id.replace(/\d+/g, timestamp);
      }
      if (field.name) {
        field.name = field.name.replace(/\d+/g, timestamp);
      }
      if (field.htmlFor) {
        field.htmlFor = field.htmlFor.replace(/\d+/g, timestamp);
      }
    });
    clone
      .querySelectorAll("[data-select-dependent-fields-value]")
      .forEach((field) => {
        const dependentFields = JSON.parse(
          field.dataset.selectDependentFieldsValue,
        );
        Object.entries(dependentFields).forEach(([key, name]) => {
          if (wrapper.querySelector(`[name="${name}"], [name="${name}[]"]`))
            dependentFields[key] = name.replace(/\d+/g, timestamp);
        });
        field.dataset.selectDependentFieldsValue =
          JSON.stringify(dependentFields);
      });

    wrapper.parentNode.insertBefore(clone, wrapper.nextSibling);

    initializeComponents();
    this.refresh();

    clone.querySelector(FOCUSABLE_FIELD)?.focus();

    this.dispatch("cloned", { detail: { original: wrapper, clone } });
  }

  // Kept as an action name for host apps that wire data-action to it.
  reorder() {
    this.refresh();
  }

  toggleView(event) {
    event.preventDefault();
    const view = event.currentTarget.dataset.view;
    const table = this.element.querySelector(".nested-form-table");

    table.classList.toggle("grid-table", view === "grid");

    this.element
      .querySelectorAll('[data-toggle="nested-form-view"]')
      .forEach((btn) => {
        btn.classList.remove("active");
      });
    event.currentTarget.classList.add("active");
  }

  // Numbers only the rows that will be saved, in on-screen order.
  refresh() {
    this.initializeSortable();
    this.activeRows().forEach((row, index) => {
      const number = index + 1;

      const position = this.ownElement(row, ".hidden-position");
      if (position) position.value = number;

      const serialNo = this.ownElement(row, 'input[data-ct-id="ct_serial_no"]');
      if (serialNo) serialNo.value = number;

      this.updateCardTitle(row, number);
    });
  }

  initializeSortable() {
    const body = this.bodyElement;
    if (!body || typeof Sortable === "undefined" || Sortable.get(body)) return;

    // The body was swapped out: the old instance points at a detached node.
    this.sortable?.destroy();

    this.sortable = Sortable.create(body, {
      draggable: ROW_SELECTOR,
      handle: ".drag-handle",
      animation: 150,
      ghostClass: "ghost-class",
      dragClass: "sortable-drag",
      chosenClass: "sortable-chosen",
      forceFallback: true,
      fallbackClass: "sortable-fallback",
      fallbackOnBody: false,
      fallbackTolerance: 0,
      delay: 0,
      touchStartThreshold: 0,
      setData(dataTransfer) {
        dataTransfer.effectAllowed = "move";
      },
      onStart: (evt) => evt.from.classList.add("sortable--dragging"),
      onEnd: (evt) => {
        evt.from.classList.remove("sortable--dragging");
        evt.to.classList.remove("sortable--dragging");
      },
      onUpdate: () => this.refresh(),
    });
  }

  updateCardTitle(row, number) {
    const title = this.ownElement(row, ".card-title");
    if (!title) return;

    const { modelName, tableName } = this.element.dataset;
    const accordionId = `${tableName}-${number}`;
    title.textContent = `${modelName} ${number}`;
    title.setAttribute("data-bs-target", `#${accordionId}`);
    const collapse = this.ownElement(row, ".accordion-collapse");
    if (collapse) collapse.id = accordionId;
  }

  get bodyElement() {
    if (this.insertionNodeValue) {
      const node = this.element.querySelector(this.insertionNodeValue);
      if (node) return node;
    }
    return (
      this.ownBody ?? (this.hasContainerTarget ? this.containerTarget : null)
    );
  }

  // A nested form inside a card has its own body; skip those.
  get ownBody() {
    return (
      Array.from(this.element.querySelectorAll(BODY_SELECTOR)).find(
        (body) =>
          body.closest(`[data-controller~="${this.identifier}"]`) ===
          this.element,
      ) ?? null
    );
  }

  // Direct children only: rows of nested forms inside a card belong to those
  // forms.
  get rows() {
    const body = this.bodyElement;
    if (!body) return [];
    return Array.from(body.children).filter((child) =>
      child.matches(ROW_SELECTOR),
    );
  }

  // Rows marked for destruction are skipped by their _destroy value, not by
  // visibility: rows inside a collapsed accordion or an inactive form step
  // are hidden too, but they are still saved.
  activeRows() {
    return this.rows.filter((row) => !this.markedForDestroy(row));
  }

  markedForDestroy(row) {
    const destroyField = this.destroyFieldFor(row);
    if (destroyField?.type === "checkbox") return destroyField.checked;
    return destroyField?.value === "1";
  }

  destroyFieldFor(row) {
    return (
      this.ownElement(row, "[data-nested-destroy-field]") ||
      this.ownElement(row, 'input[name*="_destroy"]') ||
      this.ownElement(row, ".destroy-field")
    );
  }

  // First match inside the row that belongs to the row itself, not to a
  // nested form rendered inside it.
  ownElement(row, selector) {
    return (
      Array.from(row.querySelectorAll(selector)).find(
        (element) => element.closest(ROW_SELECTOR) === row,
      ) ?? null
    );
  }
}
