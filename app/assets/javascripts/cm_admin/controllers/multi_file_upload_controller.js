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

    const files = Array.from(this.inputTarget.files || []);

    // A new selection replaces the previous one: drop wrappers whose file is
    // no longer selected. Uploads that already finished are kept — their
    // hidden signed_id input still submits correctly.
    Array.from(this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR)).forEach(
      (wrapper) => {
        const upload = wrapper._upload;
        if (upload && !files.includes(upload.file) && !upload.uploader?.completed) {
          upload.uploader?.abort();
          wrapper.remove();
        }
      },
    );

    if (files.length === 0) {
      this.showLabel();
      return;
    }

    const maxSizeBytes = this.inputTarget.dataset.maxFileSize;
    if (maxSizeBytes) {
      const validation = FileSizeValidator.validateMultipleFiles(files, parseInt(maxSizeBytes));

      if (!validation.isValid) {
        FileSizeValidator.showFileSizeError(parseInt(maxSizeBytes), validation.oversizedFiles.length);
        Array.from(this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR)).forEach(
          (wrapper) => {
            if (wrapper._upload && !wrapper._upload.uploader?.completed) {
              wrapper._upload.uploader?.abort();
              wrapper.remove();
            }
          },
        );
        this.clearInput();
        this.showLabel();
        return;
      }
    }

    const elementId = this.inputTarget.getAttribute("id") || "";
    const trackedFiles = new Set(
      Array.from(this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR))
        .map((wrapper) => wrapper._upload?.file)
        .filter(Boolean),
    );

    files.forEach((file) => {
      if (trackedFiles.has(file)) return;

      // Skip files that already finished uploading — otherwise their file data
      // would also post with the form, attaching the same file twice.
      const alreadyUploaded = Array.from(
        this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR),
      ).some(
        (wrapper) =>
          wrapper._upload?.uploader?.completed &&
          wrapper._upload.file.name === file.name &&
          wrapper._upload.file.size === file.size,
      );
      if (alreadyUploaded) {
        this.removeFileFromInput(file);
        return;
      }

      const destroyWrapper = buildDestroyAttachmentWrapper({
        attachmentName: `${elementId}_attachments`,
      });
      destroyWrapper._upload = { file, uploader: null };

      destroyWrapper.appendChild(buildFilePreviewElement(file));

      destroyWrapper.appendChild(buildUploadFileInfoElement(file));

      destroyWrapper.appendChild(
        buildRemoveButtonElement({
          action: "click->multi-file-upload#removeAttachment",
          iconClass: "fa-regular fa-xmark",
        }),
      );

      this.previewTarget.appendChild(destroyWrapper);

      if (this.uploadUrl) this.startDirectUpload(file, destroyWrapper);
    });
  }

  startDirectUpload(file, destroyWrapper) {
    const progressEl = buildUploadProgressElement();
    destroyWrapper.appendChild(progressEl);

    const uploader = new DirectFileUploader(file, this.uploadUrl, {
      onProgress: (fraction) => updateUploadProgress(progressEl, fraction),
    });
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
        this.removeFileFromInput(file);
      })
      .catch((error) => {
        if (error.name === "AbortError") return;
        markUploadProgressFailed(progressEl, "click->multi-file-upload#retryUpload");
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

  removeFileFromInput(file) {
    if (!this.hasInputTarget) return;
    const dataTransfer = new DataTransfer();
    for (const selectedFile of this.inputTarget.files) {
      if (selectedFile !== file) dataTransfer.items.add(selectedFile);
    }
    this.inputTarget.files = dataTransfer.files;
  }

  disconnect() {
    this.previewTarget
      ?.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR)
      .forEach((wrapper) => wrapper._upload?.uploader?.abort());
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

    const upload = destroyEl._upload;
    if (!upload) return;

    upload.uploader?.abort();
    this.removeFileFromInput(upload.file);
    destroyEl.remove();

    if (!this.inputTarget.files || this.inputTarget.files.length === 0) {
      this.showLabel();
    }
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

  clearInput() {
    if (!this.hasInputTarget) return;
    this.inputTarget.value = "";
  }
}
