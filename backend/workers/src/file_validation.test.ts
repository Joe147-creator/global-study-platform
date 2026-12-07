import { describe, expect, it } from 'vitest';

import {
  FileValidationError,
  sanitizeOriginalFilename,
  validateFileBytes,
} from './file_validation';

describe('server-side file signature validation', () => {
  it('accepts a PDF only when its signature matches the declared MIME type', () => {
    const pdf = new TextEncoder().encode('%PDF-1.7');
    expect(validateFileBytes(pdf, 'application/pdf').fileFormat).toBe('pdf');
    expect(() => validateFileBytes(pdf, 'image/png')).toThrow(
      FileValidationError,
    );
  });

  it('recognizes JPEG and PNG signatures independent of filename extensions', () => {
    const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0x00]);
    const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

    expect(validateFileBytes(jpeg, 'image/jpeg').fileFormat).toBe('jpeg');
    expect(validateFileBytes(png, 'image/png').fileFormat).toBe('png');
    expect(() => validateFileBytes(jpeg, 'image/png')).toThrow(
      FileValidationError,
    );
  });

  it('rejects empty, oversized, and unsupported payloads', () => {
    expect(() => validateFileBytes(new Uint8Array(), 'application/pdf')).toThrow(
      FileValidationError,
    );
    expect(() =>
      validateFileBytes(new Uint8Array([1, 2, 3]), 'application/x-msdownload'),
    ).toThrow(FileValidationError);
    expect(() =>
      validateFileBytes(
        new Uint8Array([0x25, 0x50, 0x44, 0x46, 0x2d]),
        'application/pdf',
        4,
      ),
    ).toThrow(FileValidationError);
  });

  it('sanitizes filenames for display without using them as object keys', () => {
    expect(sanitizeOriginalFilename('../../notes.pdf')).toBe('.._.._notes.pdf');
    expect(sanitizeOriginalFilename('')).toBe('study-material');
  });
});
