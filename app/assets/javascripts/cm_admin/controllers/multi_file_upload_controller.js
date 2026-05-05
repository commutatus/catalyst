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
import { FileFormatValidator } from "cm_admin/utils/file_format_validator";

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

    const formatValidation = FileFormatValidator.validateMultipleFiles(
      files,
      this.inputTarget,
    );
    if (!formatValidation.isValid) {
      FileFormatValidator.showFormatError(formatValidation.invalidFiles);
      this.clearInput();
      this.showLabel();
      return;
    }

    const maxSizeBytes = this.inputTarget.dataset.maxFileSize;
    if (maxSizeBytes) {
      const validation = FileSizeValidator.validateMultipleFiles(
        files,
        parseInt(maxSizeBytes),
      );

      if (!validation.isValid) {
        FileSizeValidator.showFileSizeError(
          parseInt(maxSizeBytes),
          validation.oversizedFiles.length,
        );
        this.clearInput();
        this.showLabel();
        return;
      }
    }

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

    const destroyEl = event.currentTarget.closest(DESTROY_ATTACHMENT_SELECTOR);
    if (!destroyEl) return;

    const arId = destroyEl.dataset.arId;
    if (arId) {
      destroyEl.classList.add("hidden");

      const hiddenInput = document.createElement("input");
      hiddenInput.type = "text";
      hiddenInput.name = ATTACHMENT_DESTROY_IDS_INPUT_NAME;
      hiddenInput.value = arId;
      destroyEl.appendChild(hiddenInput);
      return;
    }

    if (!this.hasInputTarget) return;
    const removedFileIndex = destroyEl.dataset.index;
    if (removedFileIndex === undefined || removedFileIndex === null) return;

    const selectedFiles = this.inputTarget.files;
    const dataTransfer = new DataTransfer();
    for (let fileIndex = 0; fileIndex < selectedFiles.length; fileIndex += 1) {
      if (fileIndex !== Number(removedFileIndex)) {
        dataTransfer.items.add(selectedFiles[fileIndex]);
      }
    }
    this.inputTarget.files = dataTransfer.files;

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
      onFilesSet: (files) => {
        const formatValidation = FileFormatValidator.validateMultipleFiles(
          files,
          this.inputTarget,
        );
        if (!formatValidation.isValid) {
          FileFormatValidator.showFormatError(formatValidation.invalidFiles);
          return;
        }
        this.inputChanged();
      },
    });
  }

  hideLabel() {
    this.labelTarget?.classList.add("hidden");
  }

  showLabel() {
    this.labelTarget?.classList.remove("hidden");
  }

  clearInput() {
    if (!this.hasInputTarget) return;
    this.inputTarget.value = "";
  }
}
