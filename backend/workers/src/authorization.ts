export interface Actor {
  id: string;
  role: string;
}

export interface ResourceAccessRecord {
  id: string;
  owner_id: string;
  visibility: 'public' | 'private';
  status: string;
  moderation_status: string;
  is_flagged: boolean;
}

export interface FileAccessRecord {
  visibility: 'public' | 'private';
  moderation_status: string;
  validation_status: string;
  resource: ResourceAccessRecord;
}

export function canManageResource(
  actor: Actor,
  resource: ResourceAccessRecord,
): boolean {
  if (actor.role === 'moderator' || actor.role === 'admin') return true;
  return (
    actor.id === resource.owner_id &&
    (resource.status === 'draft' || resource.status === 'pending')
  );
}

export function canWithdrawResource(
  actor: Actor,
  resource: ResourceAccessRecord,
): boolean {
  if (actor.role === 'moderator' || actor.role === 'admin') return true;
  return actor.id === resource.owner_id && resource.status !== 'archived';
}

export function canReadFile(
  actor: Actor | null,
  file: FileAccessRecord,
): boolean {
  if (file.validation_status !== 'approved') return false;

  const resource = file.resource;
  const isPubliclyAvailable =
    resource.visibility === 'public' &&
    resource.status === 'published' &&
    resource.moderation_status === 'approved' &&
    !resource.is_flagged &&
    file.visibility === 'public' &&
    file.moderation_status === 'approved';

  if (isPubliclyAvailable) return true;
  if (!actor) return false;
  if (actor.id === resource.owner_id) return true;
  return actor.role === 'moderator' || actor.role === 'admin';
}
