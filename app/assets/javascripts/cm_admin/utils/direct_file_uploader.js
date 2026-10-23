import { DirectUpload } from "@rails/activestorage";

// Uploads a File via Active Storage's direct upload (browser -> service).
// Resolves with the blob's signed_id, which can be submitted in place of the
// file so the record attaches it like a regular upload.
export class DirectFileUploader {
  constructor(file, url, { onProgress } = {}) {
    this.onProgress = onProgress;
    this.aborted = false;
    this.completed = false;
    this.createXhr = null;
    this.storeXhr = null;

    this.directUpload = new DirectUpload(file, url, {
      directUploadWillCreateBlobWithXHR: (xhr) => {
        this.createXhr = xhr;
      },
      directUploadWillStoreFileWithXHR: (xhr) => {
        this.storeXhr = xhr;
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
      this.directUpload.create((error, blob) => {
        if (this.aborted) {
          reject(abortError());
        } else if (error) {
          reject(error instanceof Error ? error : new Error(String(error)));
        } else {
          this.completed = true;
          resolve(blob.signed_id);
        }
      });
    });
  }

  abort() {
    if (this.completed) return;
    this.aborted = true;
    this.createXhr?.abort();
    this.storeXhr?.abort();
  }
}

const abortError = () => {
  const error = new Error("Upload aborted");
  error.name = "AbortError";
  return error;
};
