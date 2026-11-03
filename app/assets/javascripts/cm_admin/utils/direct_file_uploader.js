import { DirectUpload } from "@rails/activestorage";

// Uploads a File via Active Storage's direct upload (browser -> service).
// Resolves with the blob's signed_id, which can be submitted in place of the
// file so the record attaches it like a regular upload.
export class DirectFileUploader {
  constructor(file, url, { onProgress } = {}) {
    this.onProgress = onProgress;
    this.aborted = false;
    this.completed = false;
    this.settled = false;
    this.createXhr = null;
    this.storeXhr = null;

    this.directUpload = new DirectUpload(file, url, {
      directUploadWillCreateBlobWithXHR: (xhr) => {
        this.createXhr = this.watchXhr(xhr);
      },
      directUploadWillStoreFileWithXHR: (xhr) => {
        this.storeXhr = this.watchXhr(xhr);
        xhr.upload.addEventListener("progress", (event) => {
          if (event.lengthComputable && this.onProgress) {
            this.onProgress(Math.min(event.loaded / event.total, 0.99));
          }
        });
      },
    });
  }

  upload() {
    return new Promise((resolve, reject) => {
      this.rejectUpload = reject;

      this.directUpload.create((error, blob) => {
        if (this.aborted) {
          this.settle(() => reject(abortError()));
        } else if (error) {
          this.settle(() =>
            reject(error instanceof Error ? error : new Error(String(error))),
          );
        } else {
          this.completed = true;
          this.settle(() => resolve(blob.signed_id));
        }
      });
    });
  }

  abort() {
    if (this.completed || this.aborted) return;
    this.aborted = true;
    this.createXhr?.abort();
    this.storeXhr?.abort();
    // Active Storage never calls back for an aborted request, and an abort
    // during checksumming has no request to cancel yet, so settle here.
    if (this.rejectUpload) this.settle(() => this.rejectUpload(abortError()));
  }

  // DirectUpload hands each XHR over after open() but before send(), and only
  // listens for load/error - so an aborted request would never settle.
  watchXhr(xhr) {
    if (this.aborted) {
      // abort() before send() does not stop the request, so skip sending it:
      // otherwise a file removed mid-checksum would still upload in full.
      xhr.send = () => {};
      return xhr;
    }
    xhr.addEventListener("abort", () => {
      if (this.rejectUpload) this.settle(() => this.rejectUpload(abortError()));
    });
    return xhr;
  }

  settle(callback) {
    if (this.settled) return;
    this.settled = true;
    callback();
  }
}

const abortError = () => {
  const error = new Error("Upload aborted");
  error.name = "AbortError";
  return error;
};
