import { Controller } from "@hotwired/stimulus";

import {
  buildDestroyAttachmentWrapper,
  buildPreviewImageElement,
  buildRemoveButtonElement,
  ATTACHMENT_DESTROY_IDS_INPUT_NAME,
  DESTROY_ATTACHMENT_SELECTOR,
  handleUploadDragLeave,
  handleUploadDragOver,
  handleUploadDrop,
  truncateUploadFileName,
} from "cm_admin/controllers/upload_preview_helpers";
import { FileSizeValidator } from "cm_admin/utils/file_size_validator";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  inputChanged() {
    if (!this.hasInputTarget || !this.hasPreviewTarget) return;

    const file = this.inputTarget.files?.[0];
    this.previewTarget.innerHTML = "";

    if (!file) {
      this.showLabel();
      return;
    }

    const maxSizeBytes = this.inputTarget.dataset.maxFileSize;
    if (maxSizeBytes) {
      const isValid = FileSizeValidator.validateFileSize(file, parseInt(maxSizeBytes));
      if (!isValid) {
        FileSizeValidator.showFileSizeError(parseInt(maxSizeBytes), 1);
        this.clearInput();
        this.showLabel();
        return;
      }
    }

    this.hideLabel();

    const destroyWrapper = buildDestroyAttachmentWrapper({});
    destroyWrapper.appendChild(buildPreviewImageElement(file));

    const fileNameSpan = document.createElement("span");
    fileNameSpan.className = "btn-link";
    fileNameSpan.textContent = truncateUploadFileName(file.name);
    destroyWrapper.appendChild(fileNameSpan);

    destroyWrapper.appendChild(
      buildRemoveButtonElement({
        action: "click->single-file-upload#removeAttachment",
        iconClass: "fa-regular fa-xmark",
      }),
    );
    this.previewTarget.appendChild(destroyWrapper);
  }

  removeAttachment(event) {
    event.preventDefault();

    const destroyEl = event.currentTarget.closest(DESTROY_ATTACHMENT_SELECTOR);
    if (!destroyEl) return;

    const arId = destroyEl.dataset.arId;

    // Existing attachment: mark for deletion
    if (arId) {
      destroyEl.classList.add("hidden");

      const hiddenInput = document.createElement("input");
      hiddenInput.type = "hidden";
      hiddenInput.name = ATTACHMENT_DESTROY_IDS_INPUT_NAME;
      hiddenInput.value = arId;
      this.element.appendChild(hiddenInput);

      this.clearInput();
      this.showLabel();
      return;
    }

    // Newly selected file: just clear
    this.clearInput();
    if (this.hasPreviewTarget) this.previewTarget.innerHTML = "";
    this.showLabel();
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
      maxFiles: 1,
      onFilesSet: () => this.inputChanged(),
    });
  }

  clearInput() {
    if (!this.hasInputTarget) return;
    this.inputTarget.value = "";
  }

  hideLabel() {
    this.labelTarget?.classList.add("hidden");
  }

  showLabel() {
    this.labelTarget?.classList.remove("hidden");
  }
}
