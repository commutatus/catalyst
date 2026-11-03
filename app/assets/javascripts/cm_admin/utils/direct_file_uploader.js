import { DirectUpload } from "@rails/activestorage";

// Uploads a File via Active Storage's direct upload (browser -> service).
// Resolves with the blob's signed_id, which can be submitted in place of the
// file so the record attaches it like a regular upload.
export class DirectFileUploader {
  constructor(file, url, { onProgress } = {}) {
    this.aborted = false;
    this.completed = false;

    const watch = (xhr) => {
      // Requests are handed over before send(), when abort() can't stop them.
      if (this.aborted) xhr.send = () => {};
      this.xhr = xhr;
    };

    this.directUpload = new DirectUpload(file, url, {
      directUploadWillCreateBlobWithXHR: watch,
      directUploadWillStoreFileWithXHR: (xhr) => {
        watch(xhr);
        xhr.upload.addEventListener("progress", (event) => {
          if (event.lengthComputable && onProgress) {
            onProgress(Math.min(event.loaded / event.total, 0.99));
          }
        });
      },
    });
  }

  upload() {
    return new Promise((resolve, reject) => {
      this.reject = reject;
      this.directUpload.create((error, blob) => {
        if (this.aborted) return;
        if (error) return reject(new Error(error));
        this.completed = true;
        resolve(blob.signed_id);
      });
    });
  }

  abort() {
    if (this.completed || this.aborted) return;
    this.aborted = true;
    this.xhr?.abort();
    // Active Storage never calls back for an aborted request, so reject here.
    this.reject?.(abortError());
  }
}

const abortError = () => {
  const error = new Error("Upload aborted");
  error.name = "AbortError";
  return error;
};
