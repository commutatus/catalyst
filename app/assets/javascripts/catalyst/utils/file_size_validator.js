export class FileSizeValidator {
  static formatBytes(bytes) {
    const units = ["B", "KB", "MB", "GB"];
    let size = bytes;
    let unitIndex = 0;

    while (size >= 1024 && unitIndex < units.length - 1) {
      size /= 1024;
      unitIndex++;
    }

    return `${size.toFixed(size < 10 ? 1 : 0)}${units[unitIndex]}`;
  }

  static showFileSizeError(maxSizeBytes, fileCount = 1) {
    const displayText = this.formatBytes(maxSizeBytes);
    const message =
      fileCount > 1
        ? `${fileCount} files exceed the size limit. File size should be less than ${displayText}.`
        : `File size should be less than ${displayText}.`;

    alert(message);
  }

  static validateFileSize(file, maxSizeBytes) {
    return file.size <= maxSizeBytes;
  }

  static validateMultipleFiles(files, maxSizeBytes) {
    const oversizedFiles = Array.from(files).filter(
      (file) => file.size > maxSizeBytes,
    );
    return {
      isValid: oversizedFiles.length === 0,
      oversizedFiles,
    };
  }
}
