export class FileFormatValidator {
  static getAllowedFormats(inputElement) {
    const acceptAttr = inputElement?.getAttribute("accept");
    if (!acceptAttr) {
      return { extensions: [], mimeTypes: [] };
    }

    const extensions = acceptAttr
      .split(",")
      .map((format) => format.trim().replace(/^\./, ""))
      .filter((format) => !format.includes("/"));

    const mimeTypes = acceptAttr
      .split(",")
      .map((format) => format.trim())
      .filter((format) => format.includes("/"));

    return {
      extensions,
      mimeTypes,
    };
  }

  static validateFileFormat(file, inputElement) {
    const { extensions, mimeTypes } = this.getAllowedFormats(inputElement);

    if (extensions.length === 0 && mimeTypes.length === 0) {
      return true;
    }

    const extension = this.getFileExtension(file.name);
    const mimeType = file.type;

    const isExtensionValid = extensions.includes(extension);
    const isMimeTypeValid = mimeTypes.includes(mimeType);

    return isExtensionValid || isMimeTypeValid;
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

  static showFormatError(invalidFiles) {
    const fileNames = invalidFiles.map((file) => file.name).join(", ");
    alert(
      `Unsupported file format(s): ${fileNames}\n\nPlease upload a valid file format.`,
    );
  }
}
