import { Controller } from "@hotwired/stimulus";

import {
  buildDestroyAttachmentWrapper,
  buildPreviewImageElement,
  buildRemoveButtonElement,
  handleUploadDragLeave,
  handleUploadDragOver,
  handleUploadDrop,
  truncateUploadFileName,
} from "cm_admin/controllers/upload_preview_helpers";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  inputChanged() {
    if (!this.hasInputTarget || !this.hasPreviewTarget) return;

    const files = this.inputTarget.files;
    this.previewTarget.innerHTML = "";

    if (!files || files.length === 0) {
      this.showLabel();
      return;
    }

    this.hideLabel();

    const elementId = this.inputTarget.getAttribute("id") || "";

    Array.from(files).forEach((file, index) => {
      const destroyWrapper = buildDestroyAttachmentWrapper({
        index,
        attachmentName: `${elementId}_attachments`,
      });

      destroyWrapper.appendChild(buildPreviewImageElement(file));

      const fileNameSpan = document.createElement("span");
      fileNameSpan.className = "btn-link";
      fileNameSpan.textContent = truncateUploadFileName(file.name);
      destroyWrapper.appendChild(fileNameSpan);

      destroyWrapper.appendChild(
        buildRemoveButtonElement({
          action: "click->multi-file-upload#removeAttachment",
          iconClass: "fa-regular fa-xmark",
        }),
      );

      this.previewTarget.appendChild(destroyWrapper);
    });
  }

  removeAttachment(event) {
    event.preventDefault();

    const destroyEl = event.currentTarget.closest(
      '[data-section="destroy-attachment"]',
    );
    if (!destroyEl) return;

    const arId = destroyEl.dataset.arId;
    if (arId) {
      destroyEl.classList.add("hidden");

      const hiddenInput = document.createElement("input");
      hiddenInput.type = "text";
      hiddenInput.name = "attachment_destroy_ids[]";
      hiddenInput.value = arId;
      destroyEl.appendChild(hiddenInput);
      return;
    }

    if (!this.hasInputTarget) return;
    const index = destroyEl.dataset.index;
    if (index === undefined || index === null) return;

    const files = this.inputTarget.files;
    const dt = new DataTransfer();
    for (let i = 0; i < files.length; i += 1) {
      if (i !== Number(index)) dt.items.add(files[i]);
    }
    this.inputTarget.files = dt.files;

    this.inputChanged();
  }

  dragover(event) {
    handleUploadDragOver({ event, labelTarget: this.labelTarget });
  }

  dragenter(event) {
    handleUploadDragOver({ event, labelTarget: this.labelTarget });
  }

  dragleave(event) {
    handleUploadDragLeave({
      event,
      element: this.element,
      labelTarget: this.labelTarget,
    });
  }

  drop(event) {
    if (!this.hasInputTarget) return;
    handleUploadDrop({
      event,
      element: this.element,
      labelTarget: this.labelTarget,
      inputTarget: this.inputTarget,
      onFilesSet: () => this.inputChanged(),
    });
  }

  hideLabel() {
    this.labelTarget?.classList.add("hidden");
  }

  showLabel() {
    this.labelTarget?.classList.remove("hidden");
  }
}
