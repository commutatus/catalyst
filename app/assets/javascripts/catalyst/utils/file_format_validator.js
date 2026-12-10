export class FileFormatValidator {
  static getAllowedFormats(inputElement) {
    const acceptAttr = inputElement?.getAttribute("accept");
    if (!acceptAttr) {
      return { extensions: [], mimeTypes: [] };
    }

    const formats = acceptAttr
      .split(",")
      .map((format) => format.trim().toLowerCase())
      .filter(Boolean);

    return {
      extensions: formats
        .filter((format) => format.startsWith("."))
        .map((format) => format.slice(1)),
      mimeTypes: formats.filter((format) => format.includes("/")),
    };
  }

  static validateFileFormat(file, inputElement) {
    const { extensions, mimeTypes } = this.getAllowedFormats(inputElement);
    if (extensions.length === 0 && mimeTypes.length === 0) {
      return true;
    }

    const extension = this.getFileExtension(file.name);
    const mimeType = file.type?.toLowerCase();

    return (
      extensions.includes(extension) ||
      this.matchesMimeType(mimeType, mimeTypes)
    );
  }

  static matchesMimeType(mimeType, acceptedMimeTypes) {
    if (!mimeType) return false;

    return acceptedMimeTypes.some((acceptedMimeType) => {
      if (acceptedMimeType.endsWith("/*")) {
        return mimeType.startsWith(acceptedMimeType.slice(0, -1));
      }
      return mimeType === acceptedMimeType;
    });
  }

  static validateMultipleFiles(files, inputElement) {
    const invalidFiles = Array.from(files).filter(
      (file) => !this.validateFileFormat(file, inputElement),
    );

    return {
      isValid: invalidFiles.length === 0,
      invalidFiles,
    };
  }

  static getFileExtension(fileName) {
    const parts = fileName.split(".");
    return parts.length > 1 ? parts[parts.length - 1].toLowerCase() : "";
  }

  static showFormatError(invalidFiles, inputElement) {
    const fileNames = invalidFiles.map((file) => file.name).join(", ");
    const { extensions, mimeTypes } = this.getAllowedFormats(inputElement);
    const allowedFormats = [
      ...extensions.map((extension) => `.${extension}`),
      ...mimeTypes,
    ].join(", ");
    const validFormatMessage = allowedFormats
      ? `Please upload one of these formats: ${allowedFormats}.`
      : "Please upload a valid file format.";

    // toastMessage renders HTML, and file names come from the user's disk.
    const escapedNames = fileNames.replace(
      /[&<>"']/g,
      (char) => `&#${char.charCodeAt(0)};`,
    );
    window.toastMessage(
      `Unsupported file format(s): ${escapedNames}. ${validFormatMessage}`,
      "error",
    );
  }
}
