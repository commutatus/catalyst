import { Controller } from "@hotwired/stimulus";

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
    this.wrapperClassValue = this.data.get("wrapperClass") || "nested-fields";
    document
      .querySelectorAll(`.${this.wrapperClassValue}`)
      .forEach((element) => {
        element.dispatchEvent(
          this.dispatch("initialized", { detail: { wrapper: element } }),
        );
      });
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

    let insertionNode = this.containerTarget;
    if (this.insertionNodeValue) {
      insertionNode =
        this.element.querySelector(this.insertionNodeValue) ||
        document.querySelector(this.insertionNodeValue);
    }

    if (!insertionNode) {
      console.error(
        "ct-nested-forms: Insertion node not found. containerTarget:",
        this.containerTarget,
        "insertionNodeValue:",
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

    const firstInput = wrapper.querySelector("input, select, textarea");
    if (firstInput) {
      firstInput.focus();
    }

    this.dispatch("added", { detail: { wrapper } });
  }

  remove(event) {
    event.preventDefault();

    const wrapper =
      event.target.closest("tr.nested-fields") ||
      event.target.closest("div.nested-fields") ||
      event.target.closest(`.${this.wrapperClassValue}`);
    if (!wrapper) {
      console.warn("ct-nested-forms: No wrapper found for remove action");
      return;
    }

    const destroyField =
      wrapper.querySelector("[data-nested-destroy-field]") ||
      wrapper.querySelector('input[name*="_destroy"]') ||
      wrapper.querySelector(".destroy-field");

    const idField = wrapper.querySelector('input[name*="[id]"]');
    const isPersisted = idField && idField.value && idField.value !== "";

    if (destroyField) {
      if (isPersisted) {
        destroyField.value = "1";
        destroyField.setAttribute("value", "1");
        destroyField.disabled = false;
        destroyField.removeAttribute("disabled");
        if (this.animateValue) {
          wrapper.style.transition = "all 0.2s ease-out";
          wrapper.style.opacity = "0";
          wrapper.style.transform = "translateY(-10px)";

          setTimeout(() => {
            wrapper.style.display = "none";
          }, 200);
        } else {
          wrapper.style.display = "none";
        }
      } else if (this.animateValue) {
        wrapper.style.transition = "all 0.2s ease-out";
        wrapper.style.opacity = "0";
        wrapper.style.transform = "translateY(-10px)";

        setTimeout(() => {
          wrapper.remove();
        }, 200);
      } else {
        wrapper.remove();
      }
    } else if (this.animateValue) {
      wrapper.style.transition = "all 0.2s ease-out";
      wrapper.style.opacity = "0";
      wrapper.style.transform = "translateY(-10px)";

      setTimeout(() => {
        wrapper.remove();
      }, 200);
    } else {
      wrapper.remove();
    }

    // Dispatch event for any listeners
    this.dispatch("removed", { detail: { wrapper } });
  }

  clone(event) {
    event.preventDefault();

    const wrapper = event.target.closest(`.${this.wrapperClassValue}`);
    if (!wrapper) return;

    const clone = wrapper.cloneNode(true);

    clone.querySelectorAll("input, select, textarea").forEach((field) => {
      if (field.type === "checkbox" || field.type === "radio") {
        field.checked = false;
      } else if (field.type !== "hidden") {
        field.value = "";
      }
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

    this.initializeWidgets(clone);

    const firstInput = clone.querySelector("input, select, textarea");
    if (firstInput) {
      firstInput.focus();
    }

    this.dispatch("cloned", { detail: { original: wrapper, clone } });
  }

  reorder(_event) {
    const wrappers = this.containerTarget.querySelectorAll(
      `.${this.wrapperClassValue}`,
    );
    wrappers.forEach((wrapper, index) => {
      const positionField = wrapper.querySelector('input[name*="position"]');
      if (positionField) {
        positionField.value = index;
      }
    });
  }

  toggleView(event) {
    event.preventDefault();
    const view = event.currentTarget.dataset.view;
    const table = this.element.querySelector(".nested-form-table");

    if (view === "grid") {
      table.classList.add("grid-table");
    } else {
      table.classList.remove("grid-table");
    }

    this.element
      .querySelectorAll('[data-toggle="nested-form-view"]')
      .forEach((btn) => {
        btn.classList.remove("active");
      });
    event.currentTarget.classList.add("active");
  }
}
