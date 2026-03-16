export class FileSizeValidator {
  static parseSizeLimit(sizeLimit) {
    const limit = String(sizeLimit).toLowerCase().trim();
    const match = limit.match(/^(\d+(?:\.\d+)?)\s*(kb|mb|gb)?$/);

    if (!match) {
      const value = parseFloat(limit) || 2;
      return { bytes: value * 1024 * 1024, displayText: `${value}MB` };
    }

    const value = parseFloat(match[1]);
    const unit = match[2] || 'mb';

    let bytes;
    let displayText;

    switch (unit) {
      case 'kb':
        bytes = value * 1024;
        displayText = `${value}KB`;
        break;
      case 'gb':
        bytes = value * 1024 * 1024 * 1024;
        displayText = `${value}GB`;
        break;
      case 'mb':
      default:
        bytes = value * 1024 * 1024;
        displayText = `${value}MB`;
        break;
    }

    return { bytes, displayText };
  }

  static showFileSizeError(displayText, fileCount = 1) {
    const message = fileCount > 1
      ? `${fileCount} files exceed the size limit. File size should be less than ${displayText}.`
      : `File size should be less than ${displayText}.`;
    
    alert(message);
  }

  static validateFileSize(file, sizeLimit) {
    const { bytes, displayText } = this.parseSizeLimit(sizeLimit);
    const isValid = file.size <= bytes;

    return {
      isValid,
      displayText,
      bytes,
      error: isValid ? null : `File size should be less than ${displayText}.`
    };
  }

  static validateMultipleFiles(files, sizeLimit) {
    const { bytes, displayText } = this.parseSizeLimit(sizeLimit);
    const oversizedFiles = Array.from(files).filter(file => file.size > bytes);

    return {
      isValid: oversizedFiles.length === 0,
      displayText,
      bytes,
      oversizedFiles,
      error: oversizedFiles.length > 0
        ? `${oversizedFiles.length} files exceed the size limit. File size should be less than ${displayText}.`
        : null
    };
  }
}
