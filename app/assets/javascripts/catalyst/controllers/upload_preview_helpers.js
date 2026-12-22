export const DEFAULT_PREVIEW_IMAGE_SRC = "/assets/preview_unavailable.svg";

export const DESTROY_ATTACHMENT_SECTION = "destroy-attachment";
export const DESTROY_ATTACHMENT_SELECTOR = `[data-section="${DESTROY_ATTACHMENT_SECTION}"]`;
export const ATTACHMENT_DESTROY_IDS_INPUT_NAME = "attachment_destroy_ids[]";

export const truncateUploadFileName = (fileName) => {
  const maxLength = 5;
  const dotIndex = fileName.lastIndexOf(".");
  if (dotIndex <= 0) return fileName;

  const extension = fileName.split(".").pop();
  const nameWithoutExtension = fileName.substring(0, dotIndex);

  const truncatedName = `${nameWithoutExtension.substring(0, maxLength)}...${nameWithoutExtension.slice(-2)}.${extension}`;
  return truncatedName.length < fileName.length ? truncatedName : fileName;
};

const PREVIEWABLE_EXTENSIONS = new Set([
  "jpg",
  "jpeg",
  "png",
  "gif",
  "bmp",
  "webp",
  "svg",
  "avif",
  "tif",
  "tiff",
  "ico",
]);

const FILE_TYPE_ICONS = {
  pdf: "fa-file-pdf",
  doc: "fa-file-word",
  docx: "fa-file-word",
  rtf: "fa-file-word",
  odt: "fa-file-word",
  xls: "fa-file-excel",
  xlsx: "fa-file-excel",
  csv: "fa-file-csv",
  ods: "fa-file-excel",
  ppt: "fa-file-powerpoint",
  pptx: "fa-file-powerpoint",
  zip: "fa-file-zipper",
  rar: "fa-file-zipper",
  "7z": "fa-file-zipper",
  tar: "fa-file-zipper",
  gz: "fa-file-zipper",
  mp4: "fa-file-video",
  mov: "fa-file-video",
  avi: "fa-file-video",
  mkv: "fa-file-video",
  webm: "fa-file-video",
  mp3: "fa-file-audio",
  wav: "fa-file-audio",
  ogg: "fa-file-audio",
  flac: "fa-file-audio",
  txt: "fa-file-lines",
  md: "fa-file-lines",
  log: "fa-file-lines",
};

export const fileExtension = (fileName) =>
  fileName.substring(fileName.lastIndexOf(".") + 1).toLowerCase();

export const fileTypeIconClass = (fileName) =>
  `fa-regular ${FILE_TYPE_ICONS[fileExtension(fileName)] || "fa-file"}`;

export const isPreviewableImage = (fileName) =>
  PREVIEWABLE_EXTENSIONS.has(fileExtension(fileName));

export const buildFilePreviewElement = (file) => {
  if (isPreviewableImage(file.name)) {
    const img = document.createElement("img");
    img.setAttribute("height", "50");
    img.setAttribute("width", "50");
    img.className = "rounded";

    try {
      img.src = URL.createObjectURL(file);
    } catch (_e) {
      img.src = DEFAULT_PREVIEW_IMAGE_SRC;
      img.classList.add("ct-file-placeholder");
    }
    return img;
  }

  const icon = document.createElement("i");
  icon.className = `ct-upload-file-icon ${fileTypeIconClass(file.name)}`;
  return icon;
};

export const formatFileSize = (bytes) => {
  if (!bytes && bytes !== 0) return "";
  const units = ["B", "KB", "MB", "GB"];
  let size = bytes;
  let unitIndex = 0;
  while (size >= 1024 && unitIndex < units.length - 1) {
    size /= 1024;
    unitIndex += 1;
  }
  const display =
    size < 10 && unitIndex > 0 ? size.toFixed(1) : Math.round(size);
  return `${display} ${units[unitIndex]}`;
};

export const buildUploadFileInfoElement = (file) => {
  const info = document.createElement("div");
  info.className = "ct-upload-file-info";

  const fileNameSpan = document.createElement("span");
  fileNameSpan.className = "btn-link";
  fileNameSpan.textContent = truncateUploadFileName(file.name);
  info.appendChild(fileNameSpan);

  const fileSizeSpan = document.createElement("span");
  fileSizeSpan.className = "ct-upload-file-size";
  fileSizeSpan.textContent = formatFileSize(file.size);
  info.appendChild(fileSizeSpan);

  return info;
};

export const buildRemoveButtonElement = ({ action, iconClass }) => {
  const removeButton = document.createElement("button");
  removeButton.className = "btn-ghost";
  removeButton.type = "button";
  removeButton.dataset.action = action;

  const icon = document.createElement("i");
  icon.className = iconClass;
  removeButton.appendChild(icon);

  return removeButton;
};

export const buildDestroyAttachmentWrapper = ({
  index,
  attachmentName,
  arId,
}) => {
  const destroyWrapper = document.createElement("div");
  destroyWrapper.dataset.section = DESTROY_ATTACHMENT_SECTION;
  if (index !== undefined && index !== null)
    destroyWrapper.dataset.index = String(index);
  if (attachmentName) destroyWrapper.dataset.attachmentName = attachmentName;
  if (arId) destroyWrapper.dataset.arId = String(arId);
  return destroyWrapper;
};

export const buildDestroyAttachmentInput = (arId) => {
  const hiddenInput = document.createElement("input");
  hiddenInput.type = "hidden";
  hiddenInput.name = ATTACHMENT_DESTROY_IDS_INPUT_NAME;
  hiddenInput.value = arId;
  return hiddenInput;
};

export const buildUploadProgressElement = () => {
  const progress = document.createElement("div");
  progress.className = "ct-upload-progress";

  const bar = document.createElement("div");
  bar.className = "ct-upload-progress-bar";

  const fill = document.createElement("div");
  fill.className = "ct-upload-progress-fill";
  bar.appendChild(fill);
  progress.appendChild(bar);

  const status = document.createElement("div");
  status.className = "ct-upload-progress-status";

  const icon = document.createElement("i");
  icon.className = "ct-upload-progress-icon";
  status.appendChild(icon);

  const label = document.createElement("span");
  label.className = "ct-upload-progress-label";
  label.textContent = "0%";
  status.appendChild(label);

  progress.appendChild(status);

  return progress;
};

export const updateUploadProgress = (progressEl, fraction) => {
  const percent = Math.round(fraction * 100);
  const fill = progressEl.querySelector(".ct-upload-progress-fill");
  if (fill) fill.style.width = `${percent}%`;
  const label = progressEl.querySelector(".ct-upload-progress-label");
  if (label) label.textContent = `${percent}%`;
};

export const markUploadProgressComplete = (progressEl) => {
  updateUploadProgress(progressEl, 1);
  progressEl.classList.add("complete");
  const label = progressEl.querySelector(".ct-upload-progress-label");
  if (label) label.textContent = "Complete";
  progressEl
    .querySelector(".ct-upload-progress-icon")
    ?.classList.add("fa-regular", "fa-circle-check");
};

export const markUploadProgressFailed = (progressEl, retryAction) => {
  progressEl.classList.add("failed");
  progressEl.title =
    "Direct upload failed - the file will be sent with the form instead";
  progressEl
    .closest(DESTROY_ATTACHMENT_SELECTOR)
    ?.classList.add("upload-failed");

  const label = progressEl.querySelector(".ct-upload-progress-label");
  if (label) label.textContent = "Failed";

  progressEl
    .querySelector(".ct-upload-progress-icon")
    ?.classList.add("fa-solid", "fa-circle-exclamation");

  if (retryAction) {
    const retryButton = document.createElement("button");
    retryButton.type = "button";
    retryButton.className = "ct-upload-progress-retry";
    retryButton.dataset.action = retryAction;
    retryButton.title = "Try again";

    const retryIcon = document.createElement("i");
    retryIcon.className = "fa-solid fa-arrow-rotate-right";
    retryButton.appendChild(retryIcon);

    progressEl
      .querySelector(".ct-upload-progress-status")
      ?.appendChild(retryButton);
  }
};

export const handleUploadDragOver = ({ event, labelTarget }) => {
  event.preventDefault();
  event.stopPropagation();
  labelTarget?.classList.add("drag-over");
};

export const handleUploadDragLeave = ({ event, element, labelTarget }) => {
  event.preventDefault();
  event.stopPropagation();

  const relatedTarget =
    event.relatedTarget ||
    document.elementFromPoint(event.clientX, event.clientY);

  const isDraggedOutside = !relatedTarget || !element.contains(relatedTarget);
  if (isDraggedOutside) {
    labelTarget?.classList.remove("drag-over");
  }
};

export const handleUploadDrop = ({
  event,
  labelTarget,
  inputTarget,
  maxFiles,
  onFilesSet,
}) => {
  event.preventDefault();
  event.stopPropagation();
  labelTarget?.classList.remove("drag-over");

  const files = event.dataTransfer?.files;
  if (!files || files.length === 0) return;

  const dataTransfer = new DataTransfer();
  const limit = maxFiles ? Math.min(files.length, maxFiles) : files.length;
  for (let i = 0; i < limit; i += 1) {
    dataTransfer.items.add(files[i]);
  }

  inputTarget.files = dataTransfer.files;
  onFilesSet?.();
};
