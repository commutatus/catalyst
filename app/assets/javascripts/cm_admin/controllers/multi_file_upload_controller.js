import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  inputChanged() {
    if (!this.hasInputTarget || !this.hasPreviewTarget) return;

    const files = this.inputTarget.files;
    this.previewTarget.innerHTML = "";

    if (!files || files.length === 0) return;

    const elementId = this.inputTarget.getAttribute("id") || "";

    Array.from(files).forEach((file, index) => {
      const destroyWrapper = document.createElement("div");
      destroyWrapper.dataset.section = "destroy-attachment";
      destroyWrapper.dataset.index = String(index);
      destroyWrapper.dataset.attachmentName = `${elementId}_attachments`;

      const fileNameSpan = document.createElement("span");
      fileNameSpan.className = "btn-link";
      fileNameSpan.textContent = file.name;
      destroyWrapper.appendChild(fileNameSpan);

      const extension = file.name.split(".").pop()?.toLowerCase() || "";
      const allowExtension = ["jpg", "bmp", "gif", "png"];

      if (allowExtension.includes(extension)) {
        const img = document.createElement("img");
        img.setAttribute("height", "50");
        img.setAttribute("width", "50");
        img.className = "rounded";
        try {
          img.src = URL.createObjectURL(file);
        } catch (_e) {
          img.src = "/assets/preview_unavailable.png";
        }
        destroyWrapper.prepend(img);
      }

      this.previewTarget.appendChild(destroyWrapper);
    });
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
    const isDraggedOutside =
      !relatedTarget || !this.element.contains(relatedTarget);

    if (isDraggedOutside) {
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
    for (let i = 0; i < files.length; i += 1) {
      dataTransfer.items.add(files[i]);
    }
    this.inputTarget.files = dataTransfer.files;

    this.inputChanged();
  }
}
