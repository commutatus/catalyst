import { Controller } from "@hotwired/stimulus";

import {
  buildDestroyAttachmentWrapper,
  buildFilePreviewElement,
  buildRemoveButtonElement,
  buildUploadFileInfoElement,
  buildUploadProgressElement,
  markUploadProgressComplete,
  markUploadProgressFailed,
  updateUploadProgress,
  ATTACHMENT_DESTROY_IDS_INPUT_NAME,
  DESTROY_ATTACHMENT_SELECTOR,
  handleUploadDragLeave,
  handleUploadDragOver,
  handleUploadDrop,
} from "cm_admin/controllers/upload_preview_helpers";
import { FileSizeValidator } from "cm_admin/utils/file_size_validator";
import { DirectFileUploader } from "cm_admin/utils/direct_file_uploader";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  get uploadUrl() {
    return this.hasInputTarget ? this.inputTarget.dataset.directUploadUrl : null;
  }

  inputChanged() {
    if (!this.hasInputTarget || !this.hasPreviewTarget) return;

    const file = this.inputTarget.files?.[0];
    if (this.activeUploader) {
      this.activeUploader.abort();
      this.activeUploader = null;
    }
    this.clearPreview();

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
    destroyWrapper._upload = { file, uploader: null };
    destroyWrapper.appendChild(buildFilePreviewElement(file));

    destroyWrapper.appendChild(buildUploadFileInfoElement(file));

    destroyWrapper.appendChild(
      buildRemoveButtonElement({
        action: "click->single-file-upload#removeAttachment",
        iconClass: "fa-regular fa-xmark",
      }),
    );
    this.previewTarget.appendChild(destroyWrapper);

    if (this.uploadUrl) this.startDirectUpload(file, destroyWrapper);
  }

  startDirectUpload(file, destroyWrapper) {
    const progressEl = buildUploadProgressElement();
    destroyWrapper.appendChild(progressEl);

    const uploader = new DirectFileUploader(file, this.uploadUrl, {
      onProgress: (fraction) => updateUploadProgress(progressEl, fraction),
    });
    this.activeUploader = uploader;
    destroyWrapper._upload.uploader = uploader;

    uploader
      .upload()
      .then((signedId) => {
        const hiddenInput = document.createElement("input");
        hiddenInput.type = "hidden";
        hiddenInput.name = this.inputTarget.name;
        hiddenInput.value = signedId;
        destroyWrapper.appendChild(hiddenInput);
        markUploadProgressComplete(progressEl);
        this.clearInput();
        if (this.activeUploader === uploader) this.activeUploader = null;
      })
      .catch((error) => {
        if (error.name === "AbortError") return;
        markUploadProgressFailed(progressEl, "click->single-file-upload#retryUpload");
        if (this.activeUploader === uploader) this.activeUploader = null;
        // The file stays in the input, so a normal form submit still uploads it.
      });
  }

  retryUpload(event) {
    event.preventDefault();

    const destroyEl = event.currentTarget.closest(DESTROY_ATTACHMENT_SELECTOR);
    if (!destroyEl) return;

    const upload = destroyEl._upload;
    if (!upload) return;

    upload.uploader?.abort();
    destroyEl.classList.remove("upload-failed");
    destroyEl.querySelector(".cm-upload-progress")?.remove();
    this.startDirectUpload(upload.file, destroyEl);
  }

  disconnect() {
    this.activeUploader?.abort();
    this.activeUploader = null;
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
      hiddenInput.type = "text";
      hiddenInput.name = ATTACHMENT_DESTROY_IDS_INPUT_NAME;
      hiddenInput.value = arId;
      destroyEl.appendChild(hiddenInput);

      this.clearInput();
      this.showLabel();
      return;
    }

    // Newly selected file: abort any direct upload and clear
    if (this.activeUploader) {
      this.activeUploader.abort();
      this.activeUploader = null;
    }
    this.clearInput();
    this.clearPreview();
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

  clearPreview() {
    if (!this.hasPreviewTarget) return;
    this.previewTarget
      .querySelectorAll(DESTROY_ATTACHMENT_SELECTOR)
      .forEach((wrapper) => {
        if (wrapper.querySelector(`input[name="${ATTACHMENT_DESTROY_IDS_INPUT_NAME}"]`)) return;
        wrapper.remove();
      });
  }

  hideLabel() {
    this.labelTarget?.classList.add("hidden");
  }

  showLabel() {
    this.labelTarget?.classList.remove("hidden");
  }
}
