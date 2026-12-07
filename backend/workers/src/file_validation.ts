export const MAX_UPLOAD_BYTES = 20 * 1024 * 1024;

export interface ValidatedFileType {
  mimeType: 'application/pdf' | 'image/jpeg' | 'image/png';
  fileFormat: 'pdf' | 'jpeg' | 'png';
}

export class FileValidationError extends Error {
  constructor(
    readonly code: 'unsupported_mime' | 'signature_mismatch' | 'file_too_large',
  ) {
    super(code);
  }
}

export function detectFileType(bytes: Uint8Array): ValidatedFileType | null {
  if (
    bytes.length >= 5 &&
    bytes[0] === 0x25 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x44 &&
    bytes[3] === 0x46 &&
    bytes[4] === 0x2d
  ) {
    return { mimeType: 'application/pdf', fileFormat: 'pdf' };
  }
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { mimeType: 'image/jpeg', fileFormat: 'jpeg' };
  }
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return { mimeType: 'image/png', fileFormat: 'png' };
  }
  return null;
}

export function validateFileBytes(
  bytes: Uint8Array,
  declaredMimeType: string,
  maxBytes = MAX_UPLOAD_BYTES,
): ValidatedFileType {
  if (bytes.length === 0 || bytes.length > maxBytes) {
    throw new FileValidationError('file_too_large');
  }
  const mimeType = declaredMimeType.split(';', 1)[0].trim().toLowerCase();
  if (
    mimeType !== 'application/pdf' &&
    mimeType !== 'image/jpeg' &&
    mimeType !== 'image/png'
  ) {
    throw new FileValidationError('unsupported_mime');
  }

  const detected = detectFileType(bytes);
  if (!detected || detected.mimeType !== mimeType) {
    throw new FileValidationError('signature_mismatch');
  }
  return detected;
}

export function sanitizeOriginalFilename(value: string | null): string {
  const filename = (value ?? 'study-material')
    .replace(/[\\/\u0000-\u001f\u007f]/g, '_')
    .trim()
    .slice(0, 180);
  return filename || 'study-material';
}
