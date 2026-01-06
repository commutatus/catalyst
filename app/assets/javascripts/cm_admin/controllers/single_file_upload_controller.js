import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  inputChanged() {
    if (!this.hasInputTarget || !this.hasLabelTarget || !this.hasPreviewTarget)
      return;

    const file = this.inputTarget.files?.[0];
    if (!file) return;

    this.inputTarget.classList.add("hidden");
    this.labelTarget.classList.add("hidden");

    const fileName = file.name;
    const maxLength = 7;
    const parts = fileName.split(".");
    const extension = parts.length > 1 ? parts.pop() : "";
    const nameWithoutExtension = extension ? parts.join(".") : fileName;

    const truncatedName =
      nameWithoutExtension.length > maxLength && extension
        ? `${nameWithoutExtension.substring(
            0,
            maxLength
          )}...${nameWithoutExtension.slice(-2)}.${extension}`
        : fileName;

    const destroyWrapper = document.createElement("div");
    destroyWrapper.dataset.section = "destroy-attachment";
    destroyWrapper.innerHTML = `\
      <span class="btn-link">${this.escapeHtml(truncatedName)}</span>\
      <button class="btn-ghost" type="button">\
        <i class="fa-regular fa-xmark"></i>\
      </button>\
    `;

    const destroyButton = destroyWrapper.querySelector("button");
    destroyButton?.addEventListener("click", (e) => this.removeAttachment(e));

    const previewImg = document.createElement("img");
    previewImg.setAttribute("height", "50");
    previewImg.setAttribute("width", "50");
    previewImg.className = "rounded";

    const allowExtension = ["jpg", "bmp", "gif", "png"];
    const ext = (extension || "").toLowerCase();

    if (allowExtension.includes(ext)) {
      try {
        previewImg.src = URL.createObjectURL(file);
      } catch (_e) {
        previewImg.src = "/assets/preview_unavailable.png";
      }
    } else {
      previewImg.src = "/assets/preview_unavailable.png";
    }

    destroyWrapper.prepend(previewImg);

    this.previewTarget.innerHTML = "";
    this.previewTarget.appendChild(destroyWrapper);
  }

  removeAttachment(event) {
    event?.preventDefault();
    event?.stopPropagation();

    if (!this.hasInputTarget || !this.hasLabelTarget) return;

    const destroyWrapper = event?.currentTarget?.closest(
      '[data-section="destroy-attachment"]'
    );

    const arId = destroyWrapper?.dataset?.arId;

    if (destroyWrapper) {
      destroyWrapper.classList.add("hidden");

      if (arId) {
        const hiddenInput = document.createElement("input");
        hiddenInput.type = "text";
        hiddenInput.name = "attachment_destroy_ids[]";
        hiddenInput.value = arId;
        destroyWrapper.appendChild(hiddenInput);
      } else if (this.hasPreviewTarget) {
        this.previewTarget.innerHTML = "";
      }
    }

    this.inputTarget.value = "";
    this.inputTarget.classList.add("hidden");
    this.labelTarget.classList.remove("hidden");
  }

  dragover(event) {
    event.preventDefault();
    event.stopPropagation();
    this.labelTarget?.classList.add("drag-over");
  }

  dragenter(event) {
    event.preventDefault();
    event.stopPropagation();
    this.labelTarget?.classList.add("drag-over");
  }

  dragleave(event) {
    event.preventDefault();
    event.stopPropagation();

    const relatedTarget =
      event.relatedTarget ||
      document.elementFromPoint(event.clientX, event.clientY);

    if (!relatedTarget || !this.element.contains(relatedTarget)) {
      this.labelTarget?.classList.remove("drag-over");
    }
  }

  drop(event) {
    event.preventDefault();
    event.stopPropagation();
    this.labelTarget?.classList.remove("drag-over");

    if (!this.hasInputTarget) return;

    const files = event.dataTransfer?.files;
    if (!files || files.length === 0) return;

    const dataTransfer = new DataTransfer();
    dataTransfer.items.add(files[0]);
    this.inputTarget.files = dataTransfer.files;

    this.inputChanged();
  }

  escapeHtml(str) {
    return String(str)
      .replaceAll("&", "&amp;")
      .replaceAll("<", "&lt;")
      .replaceAll(">", "&gt;")
      .replaceAll('"', "&quot;")
      .replaceAll("'", "&#039;");
  }
}
