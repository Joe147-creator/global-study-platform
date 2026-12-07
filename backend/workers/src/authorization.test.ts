import { describe, expect, it } from 'vitest';

import {
  canReadFile,
  canWithdrawResource,
  type FileAccessRecord,
} from './authorization';

const publicApprovedFile: FileAccessRecord = {
  visibility: 'public',
  moderation_status: 'approved',
  validation_status: 'approved',
  resource: {
    id: 'resource-1',
    owner_id: 'owner-1',
    visibility: 'public',
    status: 'published',
    moderation_status: 'approved',
    is_flagged: false,
  },
};

describe('download authorization', () => {
  it('allows unauthenticated access to approved public files', () => {
    expect(canReadFile(null, publicApprovedFile)).toBe(true);
  });

  it('denies private files to anonymous and unrelated users', () => {
    const privateFile: FileAccessRecord = {
      ...publicApprovedFile,
      visibility: 'private',
      resource: { ...publicApprovedFile.resource, visibility: 'private' },
    };

    expect(canReadFile(null, privateFile)).toBe(false);
    expect(canReadFile({ id: 'other-user', role: 'student' }, privateFile)).toBe(
      false,
    );
    expect(canReadFile({ id: 'owner-1', role: 'student' }, privateFile)).toBe(
      true,
    );
  });

  it('denies flagged, unapproved, or unvalidated public files', () => {
    expect(
      canReadFile(null, {
        ...publicApprovedFile,
        resource: { ...publicApprovedFile.resource, is_flagged: true },
      }),
    ).toBe(false);
    expect(
      canReadFile(null, {
        ...publicApprovedFile,
        validation_status: 'pending',
      }),
    ).toBe(false);
    expect(
      canReadFile(null, {
        ...publicApprovedFile,
        resource: {
          ...publicApprovedFile.resource,
          moderation_status: 'pending',
        },
      }),
    ).toBe(false);
  });

  it('lets an owner withdraw a published resource but not another owner resource', () => {
    expect(
      canWithdrawResource(
        { id: 'owner-1', role: 'contributor' },
        publicApprovedFile.resource,
      ),
    ).toBe(true);
    expect(
      canWithdrawResource(
        { id: 'other-user', role: 'contributor' },
        publicApprovedFile.resource,
      ),
    ).toBe(false);
  });
});
