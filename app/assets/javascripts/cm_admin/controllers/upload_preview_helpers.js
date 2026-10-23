export const DEFAULT_PREVIEW_IMAGE_SRC = "/assets/preview_unavailable.png";

export const DESTROY_ATTACHMENT_SECTION = "destroy-attachment";
export const DESTROY_ATTACHMENT_SELECTOR = `[data-section="${DESTROY_ATTACHMENT_SECTION}"]`;
export const ATTACHMENT_DESTROY_IDS_INPUT_NAME = "attachment_destroy_ids[]";

export const truncateUploadFileName = (fileName) => {
  const maxLength = 7;
  const dotIndex = fileName.lastIndexOf(".");
  if (dotIndex <= 0) return fileName;

  const extension = fileName.split(".").pop();
  const nameWithoutExtension = fileName.substring(0, dotIndex);

  return nameWithoutExtension.length > maxLength
    ? `${nameWithoutExtension.substring(0, maxLength)}...${nameWithoutExtension.slice(-2)}.${extension}`
    : fileName;
};

export const isPreviewableImage = (fileName) => {
  const allowExtention = ".jpg,.bmp,.gif,.png";
  const extention = fileName
    .substring(fileName.lastIndexOf(".") + 1)
    .toLowerCase();
  return allowExtention.indexOf(extention) > -1;
};

export const buildPreviewImageElement = (file) => {
  const img = document.createElement("img");
  img.setAttribute("height", "50");
  img.setAttribute("width", "50");
  img.className = "rounded";

  if (isPreviewableImage(file.name)) {
    try {
      img.src = URL.createObjectURL(file);
    } catch (_e) {
      img.src = DEFAULT_PREVIEW_IMAGE_SRC;
    }
  } else {
    img.src = DEFAULT_PREVIEW_IMAGE_SRC;
  }

  return img;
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

export const buildUploadProgressElement = () => {
  const progress = document.createElement("div");
  progress.className = "cm-upload-progress";

  const fill = document.createElement("div");
  fill.className = "cm-upload-progress-fill";
  progress.appendChild(fill);

  return progress;
};

export const updateUploadProgress = (progressEl, fraction) => {
  const percent = Math.round(fraction * 100);
  const fill = progressEl.querySelector(".cm-upload-progress-fill");
  if (fill) fill.style.width = `${percent}%`;
};

export const markUploadProgressComplete = (progressEl) => {
  updateUploadProgress(progressEl, 1);
  progressEl.classList.add("complete");
};

export const markUploadProgressFailed = (progressEl) => {
  progressEl.classList.add("failed");
  progressEl.title = "Direct upload failed - the file will be sent with the form instead";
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
  element,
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
