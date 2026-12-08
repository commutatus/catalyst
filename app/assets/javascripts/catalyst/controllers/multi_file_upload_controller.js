import { Controller } from "@hotwired/stimulus";

import {
  buildDestroyAttachmentInput,
  buildDestroyAttachmentWrapper,
  buildFilePreviewElement,
  buildRemoveButtonElement,
  buildUploadFileInfoElement,
  buildUploadProgressElement,
  markUploadProgressComplete,
  markUploadProgressFailed,
  updateUploadProgress,
  DESTROY_ATTACHMENT_SELECTOR,
  handleUploadDragLeave,
  handleUploadDragOver,
  handleUploadDrop,
} from "catalyst/controllers/upload_preview_helpers";
import { DirectFileUploader } from "catalyst/utils/direct_file_uploader";
import { FileFormatValidator } from "catalyst/utils/file_format_validator";
import { FileSizeValidator } from "catalyst/utils/file_size_validator";
import { trackPendingUpload } from "catalyst/utils/upload_form_state";

export default class extends Controller {
  static targets = ["input", "label", "preview"];

  connect() {
    this.abortOnContainerHidden = this.abortOnContainerHidden.bind(this);
    this.element
      .closest(".ct-drawer")
      ?.addEventListener("hidden.bs.drawer", this.abortOnContainerHidden);
    this.element
      .closest(".dialog")
      ?.addEventListener("hidden.bs.dialog", this.abortOnContainerHidden);
  }

  get uploadUrl() {
    return this.hasInputTarget
      ? this.inputTarget.dataset.directUploadUrl
      : null;
  }

  inputChanged() {
    if (!this.hasInputTarget || !this.hasPreviewTarget) return;

    const files = Array.from(this.inputTarget.files || []);

    // A new selection replaces the previous one: drop wrappers whose file is
    // no longer selected. Uploads that already finished are kept — their
    // hidden signed_id input still submits correctly.
    Array.from(
      this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR),
    ).forEach((wrapper) => {
      const upload = wrapper._upload;
      if (
        upload &&
        !files.includes(upload.file) &&
        !upload.uploader?.completed
      ) {
        upload.uploader?.abort();
        upload.uploadEnded?.();
        wrapper.remove();
      }
    });

    if (files.length === 0) {
      this.showLabel();
      return;
    }

    const formatValidation = FileFormatValidator.validateMultipleFiles(
      files,
      this.inputTarget,
    );
    if (!formatValidation.isValid) {
      FileFormatValidator.showFormatError(
        formatValidation.invalidFiles,
        this.inputTarget,
      );
      this.clearInput();
      this.showLabel();
      return;
    }

    const maxSizeBytes = this.inputTarget.dataset.maxFileSize;
    if (maxSizeBytes) {
      const validation = FileSizeValidator.validateMultipleFiles(
        files,
        parseInt(maxSizeBytes, 10),
      );

      if (!validation.isValid) {
        FileSizeValidator.showFileSizeError(
          parseInt(maxSizeBytes, 10),
          validation.oversizedFiles.length,
        );
        Array.from(
          this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR),
        ).forEach((wrapper) => {
          if (wrapper._upload && !wrapper._upload.uploader?.completed) {
            wrapper._upload.uploader?.abort();
            wrapper._upload.uploadEnded?.();
            wrapper.remove();
          }
        });
        this.clearInput();
        this.showLabel();
        return;
      }
    }

    const elementId = this.inputTarget.getAttribute("id") || "";
    const trackedFiles = new Set(
      Array.from(
        this.previewTarget.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR),
      )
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
    // Capture the tracker locally: retryUpload replaces the wrapper's tracker
    // when it restarts, so the old uploader's promise must not settle against
    // the new one.
    const uploadEnded = trackPendingUpload(this.element.closest("form"));
    destroyWrapper._upload.uploadEnded = uploadEnded;

    uploader
      .upload()
      .then((signedId) => {
        uploadEnded();
        const hiddenInput = document.createElement("input");
        hiddenInput.type = "hidden";
        hiddenInput.name = this.inputTarget.name;
        hiddenInput.value = signedId;
        destroyWrapper.appendChild(hiddenInput);
        markUploadProgressComplete(progressEl);
        this.removeFileFromInput(file);
      })
      .catch((error) => {
        uploadEnded();
        if (error.name === "AbortError") return;
        markUploadProgressFailed(
          progressEl,
          "click->multi-file-upload#retryUpload",
        );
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
    upload.uploadEnded?.();
    destroyEl.classList.remove("upload-failed");
    destroyEl.querySelector(".ct-upload-progress")?.remove();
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

  abortAllUploads() {
    this.previewTarget
      ?.querySelectorAll(DESTROY_ATTACHMENT_SELECTOR)
      .forEach((wrapper) => {
        const upload = wrapper._upload;
        if (upload && !upload.uploader?.completed) {
          upload.uploader?.abort();
          upload.uploadEnded?.();
        }
      });
    // A submit deferred until uploads finish is no longer wanted once the
    // uploads are being cancelled (e.g. the drawer is closed).
    const form = this.element.closest("form");
    delete form?.dataset.waitingSubmit;
  }

  abortOnContainerHidden() {
    this.abortAllUploads();
  }

  disconnect() {
    this.abortAllUploads();
    this.element
      .closest(".ct-drawer")
      ?.removeEventListener("hidden.bs.drawer", this.abortOnContainerHidden);
    this.element
      .closest(".dialog")
      ?.removeEventListener("hidden.bs.dialog", this.abortOnContainerHidden);
  }

  removeAttachment(event) {
    event.preventDefault();

    const destroyEl = event.currentTarget.closest(DESTROY_ATTACHMENT_SELECTOR);
    if (!destroyEl) return;

    const arId = destroyEl.dataset.arId;
    if (arId) {
      destroyEl.classList.add("hidden");
      this.element.appendChild(buildDestroyAttachmentInput(arId));
      return;
    }

    const upload = destroyEl._upload;
    if (!upload) return;

    upload.uploader?.abort();
    upload.uploadEnded?.();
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
