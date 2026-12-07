import { AwsV4Signer } from 'aws4fetch';

import {
  canManageResource,
  canReadFile,
  canWithdrawResource,
  type Actor,
  type FileAccessRecord,
  type ResourceAccessRecord,
} from './authorization';
import {
  FileValidationError,
  MAX_UPLOAD_BYTES,
  sanitizeOriginalFilename,
  validateFileBytes,
} from './file_validation';

interface Env {
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  SUPABASE_SERVICE_ROLE_KEY: string;
  R2_ACCOUNT_ID: string;
  R2_ACCESS_KEY_ID: string;
  R2_SECRET_ACCESS_KEY: string;
  R2_BUCKET_NAME: string;
  CORS_ORIGIN: string;
  MAX_UPLOAD_BYTES?: string;
  BUCKET: R2Bucket;
  VALIDATION_QUEUE: Queue<ValidationJob>;
  VALIDATION_SERVICE: Fetcher;
}

interface SupabaseUser {
  id: string;
}

interface ProfileRow {
  role: string;
}

interface ResourceRow extends ResourceAccessRecord {
  current_version: number;
  licence_id: string | null;
}

interface ResourceVersionRow {
  id: string;
  version_number: number;
  resource_id?: string;
}

interface ResourceFileRow {
  id: string;
  resource_version_id: string;
  storage_key: string;
  original_filename: string;
  detected_mime_type: string | null;
  declared_mime_type: string | null;
  size_bytes: number;
  sha256_hash: string | null;
  visibility: 'public' | 'private';
  moderation_status: string;
  validation_status: string;
}

interface FileContext {
  file: ResourceFileRow;
  resource: ResourceRow;
}

interface ValidationJob {
  fileId: string;
  resourceId: string;
  storageKey: string;
  detectedMimeType: string;
  sizeBytes: number;
}

class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    readonly details?: Record<string, string>,
  ) {
    super(code);
  }
}

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const signedUrlLifetimeSeconds = 300;

export default {
  async fetch(request: Request, env: Env, _context: ExecutionContext) {
    try {
      if (request.method === 'OPTIONS') {
        return withCors(new Response(null, { status: 204 }), request, env);
      }

      const url = new URL(request.url);
      if (request.method === 'GET' && url.pathname === '/health') {
        return withCors(json({ status: 'ok' }), request, env);
      }

      const resourceCreate = request.method === 'POST' &&
        url.pathname === '/v1/resources';
      if (resourceCreate) {
        const actor = await requireActor(request, env);
        const role = await loadActorRole(env, actor.id);
        if (!['contributor', 'educator', 'moderator', 'admin'].includes(role)) {
          throw new HttpError(403, 'contributor_role_required');
        }
        return withCors(
          await createResource(request, env, { id: actor.id, role }),
          request,
          env,
        );
      }

      const resourceFileMatch = url.pathname.match(
        /^\/v1\/resources\/([^/]+)\/files$/,
      );
      if (request.method === 'POST' && resourceFileMatch) {
        const resourceId = parseUuid(resourceFileMatch[1]);
        const actor = await requireActor(request, env);
        return withCors(
          await createUploadIntent(request, env, actor, resourceId),
          request,
          env,
        );
      }

      const uploadUrlMatch = url.pathname.match(
        /^\/v1\/files\/([^/]+)\/upload-url$/,
      );
      if (request.method === 'POST' && uploadUrlMatch) {
        const fileId = parseUuid(uploadUrlMatch[1]);
        const actor = await requireActor(request, env);
        const context = await loadFileContext(env, fileId);
        const role = await loadActorRole(env, actor.id);
        if (!canManageResource({ id: actor.id, role }, context.resource)) {
          throw new HttpError(403, 'resource_access_denied');
        }
        if (context.file.detected_mime_type) {
          return withCors(
            json({
              alreadyComplete: true,
              validationStatus: context.file.validation_status,
              sha256Hash: context.file.sha256_hash,
            }),
            request,
            env,
          );
        }
        return withCors(
          json({
            alreadyComplete: false,
            uploadUrl: await signR2Url(
              env,
              context.file.storage_key,
              'PUT',
              null,
              context.file.declared_mime_type ?? undefined,
              context.file.size_bytes,
            ),
            requiredHeaders: {
              'Content-Type': context.file.declared_mime_type ?? '',
              'Content-Length': String(context.file.size_bytes),
            },
            expiresIn: signedUrlLifetimeSeconds,
          }),
          request,
          env,
        );
      }

      const completeUploadMatch = url.pathname.match(
        /^\/v1\/files\/([^/]+)\/complete-upload$/,
      );
      if (request.method === 'POST' && completeUploadMatch) {
        const fileId = parseUuid(completeUploadMatch[1]);
        const actor = await requireActor(request, env);
        return withCors(
          await completeUpload(env, actor, fileId),
          request,
          env,
        );
      }

      const withdrawMatch = url.pathname.match(
        /^\/v1\/resources\/([^/]+)\/withdraw$/,
      );
      if (request.method === 'POST' && withdrawMatch) {
        const resourceId = parseUuid(withdrawMatch[1]);
        const actor = await requireActor(request, env);
        const resource = await loadResource(env, resourceId);
        const role = await loadActorRole(env, actor.id);
        if (!canWithdrawResource({ id: actor.id, role }, resource)) {
          throw new HttpError(403, 'resource_access_denied');
        }
        await supabaseRequest<unknown>(
          env,
          `resources?id=eq.${resourceId}`,
          {
            method: 'PATCH',
            headers: { Prefer: 'return=minimal' },
            body: JSON.stringify({ status: 'archived', visibility: 'private' }),
          },
        );
        return withCors(json({ resourceId, status: 'archived' }), request, env);
      }

      const retryMatch = url.pathname.match(
        /^\/v1\/files\/([^/]+)\/retry-validation$/,
      );
      if (request.method === 'POST' && retryMatch) {
        const fileId = parseUuid(retryMatch[1]);
        const actor = await requireActor(request, env);
        const context = await loadFileContext(env, fileId);
        const role = await loadActorRole(env, actor.id);
        if (!canManageResource({ id: actor.id, role }, context.resource)) {
          throw new HttpError(403, 'resource_access_denied');
        }
        await enqueueValidation(env, context);
        return withCors(
          json({ fileId, validationStatus: 'pending' }, 202),
          request,
          env,
        );
      }

      const accessMatch = url.pathname.match(/^\/v1\/files\/([^/]+)\/access$/);
      if (request.method === 'GET' && accessMatch) {
        const fileId = parseUuid(accessMatch[1]);
        const actor = await optionalActor(request, env);
        const context = await loadFileContext(env, fileId);
        const actorWithRole = actor
          ? { ...actor, role: await loadActorRole(env, actor.id) }
          : null;
        if (!canReadFile(actorWithRole, toFileAccessRecord(context))) {
          throw new HttpError(404, 'file_not_available');
        }

        const downloadUrl = await signR2Url(
          env,
          context.file.storage_key,
          'GET',
          sanitizeOriginalFilename(context.file.original_filename),
        );
        const requestId = crypto.randomUUID();
        await supabaseRequest<unknown>(env, 'downloads', {
          method: 'POST',
          headers: { Prefer: 'return=minimal' },
          body: JSON.stringify({
            user_id: actor?.id ?? null,
            resource_file_id: fileId,
            request_id: requestId,
            bytes_served: 0,
          }),
        });
        return withCors(
          json({
            url: downloadUrl,
            expiresAt: Math.floor(Date.now() / 1000) + signedUrlLifetimeSeconds,
          }),
          request,
          env,
        );
      }

      throw new HttpError(404, 'route_not_found');
    } catch (error) {
      const response = error instanceof HttpError
        ? json(
            { error: error.code, ...error.details },
            error.status,
          )
        : json({ error: 'storage_service_unavailable' }, 502);
      return withCors(response, request, env);
    }
  },

  async queue(
    batch: MessageBatch<ValidationJob>,
    env: Env,
  ): Promise<void> {
    for (const message of batch.messages) {
      try {
        await processValidationJob(message.body, env);
        message.ack();
      } catch {
        message.retry({ delaySeconds: 60 });
      }
    }
  },
};

async function createResource(
  request: Request,
  env: Env,
  actor: Actor,
): Promise<Response> {
  const payload = await readJson(request, 32 * 1024);
  const title = boundedString(payload.title, 1, 300, 'invalid_title');
  const description = boundedString(payload.description ?? '', 0, 10000, 'invalid_description');
  const visibility = parseVisibility(payload.visibility);
  const language = payload.language === 'sw' ? 'sw' : payload.language === 'en' || payload.language == null
    ? 'en'
    : null;
  if (!language) throw new HttpError(400, 'invalid_language');
  const licenceId = nullableUuid(payload.licence_id);
  if (!licenceId) throw new HttpError(400, 'licence_required');

  const body: Record<string, unknown> = {
    owner_id: actor.id,
    title,
    description,
    language,
    resource_type: boundedString(
      payload.resource_type ?? 'document',
      1,
      64,
      'invalid_resource_type',
    ),
    visibility,
    moderation_status: 'pending',
    status: 'pending',
    licence_id: licenceId,
    academic_year: boundedOptionalString(payload.academic_year, 32),
    file_format: boundedOptionalString(payload.file_format, 32),
    category_id: nullableUuid(payload.category_id),
    country_id: nullableUuid(payload.country_id),
    education_level_id: nullableUuid(payload.education_level_id),
    institution_id: nullableUuid(payload.institution_id),
    programme_id: nullableUuid(payload.programme_id),
    course_id: nullableUuid(payload.course_id),
    subject_id: nullableUuid(payload.subject_id),
    topic_id: nullableUuid(payload.topic_id),
  };
  const rows = await supabaseRequest<ResourceRow[]>(env, 'resources', {
    method: 'POST',
    headers: { Prefer: 'return=representation' },
    body: JSON.stringify(body),
  });
  const resource = rows[0];
  if (!resource) throw new HttpError(502, 'resource_create_failed');
  return json({ id: resource.id, status: resource.status }, 201);
}

async function createUploadIntent(
  request: Request,
  env: Env,
  actor: SupabaseUser,
  resourceId: string,
): Promise<Response> {
  const resource = await loadResource(env, resourceId);
  const role = await loadActorRole(env, actor.id);
  const actorWithRole = { id: actor.id, role };
  if (
    !['contributor', 'educator', 'moderator', 'admin'].includes(role) ||
    !canManageResource(actorWithRole, resource)
  ) {
    throw new HttpError(403, 'resource_access_denied');
  }

  const payload = await readJson(request, 8 * 1024);
  const requestedVisibility = parseVisibility(payload.visibility);
  if (requestedVisibility !== resource.visibility) {
    throw new HttpError(400, 'visibility_mismatch');
  }
  const sizeBytes = payload.sizeBytes;
  const maxBytes = configuredUploadLimit(env);
  if (
    typeof sizeBytes !== 'number' ||
    !Number.isSafeInteger(sizeBytes) ||
    sizeBytes <= 0
  ) {
    throw new HttpError(400, 'invalid_file_size');
  }
  if (sizeBytes > maxBytes) throw new HttpError(413, 'file_too_large');

  const declaredMimeType = parseDeclaredMimeType(payload.mimeType);
  const filename = sanitizeOriginalFilename(
    typeof payload.filename === 'string' ? payload.filename : null,
  );
  const fileId = crypto.randomUUID();
  const storageKey = `quarantine/${resourceId}/${fileId}`;

  const versions = await supabaseRequest<ResourceVersionRow[]>(
    env,
    `resource_versions?resource_id=eq.${resourceId}&select=id,version_number&order=version_number.desc&limit=1`,
  );
  let version = versions[0];
  if (!version) {
    const created = await supabaseRequest<ResourceVersionRow[]>(
      env,
      'resource_versions',
      {
        method: 'POST',
        headers: { Prefer: 'return=representation' },
        body: JSON.stringify({
          resource_id: resourceId,
          version_number: resource.current_version,
          created_by: actor.id,
          change_summary: 'Initial uploaded version',
        }),
      },
    );
    version = created[0];
  }
  if (!version) throw new HttpError(502, 'resource_version_create_failed');

  await supabaseRequest<ResourceFileRow[]>(env, 'resource_files', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify({
      id: fileId,
      resource_version_id: version.id,
      storage_key: storageKey,
      original_filename: filename,
      declared_mime_type: declaredMimeType,
      size_bytes: sizeBytes,
      visibility: requestedVisibility,
      moderation_status: 'pending',
      validation_status: 'pending',
    }),
  });

  return json(
    {
      fileId,
      uploadUrl: await signR2Url(
        env,
        storageKey,
        'PUT',
        null,
        declaredMimeType,
        sizeBytes,
      ),
      requiredHeaders: {
        'Content-Type': declaredMimeType,
        'Content-Length': String(sizeBytes),
      },
      expiresIn: signedUrlLifetimeSeconds,
    },
    201,
  );
}

async function completeUpload(
  env: Env,
  actor: SupabaseUser,
  fileId: string,
): Promise<Response> {
  const context = await loadFileContext(env, fileId);
  const role = await loadActorRole(env, actor.id);
  if (!canManageResource({ id: actor.id, role }, context.resource)) {
    throw new HttpError(403, 'resource_access_denied');
  }
  if (context.file.detected_mime_type) {
    return json(
      {
        fileId,
        validationStatus: context.file.validation_status,
        moderationStatus: context.file.moderation_status,
      },
      202,
    );
  }

  const object = await env.BUCKET.get(context.file.storage_key, {
    range: { offset: 0, length: 8 },
  });
  if (!object) throw new HttpError(404, 'uploaded_object_not_found');
  const maxBytes = configuredUploadLimit(env);
  if (
    object.size !== context.file.size_bytes ||
    object.size <= 0 ||
    object.size > maxBytes
  ) {
    throw new HttpError(400, 'uploaded_size_mismatch');
  }

  const prefix = new Uint8Array(await object.arrayBuffer());
  let detected;
  try {
    detected = validateFileBytes(
      prefix,
      context.file.declared_mime_type ?? '',
      maxBytes,
    );
  } catch (error) {
    if (error instanceof FileValidationError) {
      const status = error.code === 'unsupported_mime' ? 415 : 400;
      throw new HttpError(status, error.code);
    }
    throw error;
  }

  await supabaseRequest<unknown>(
    env,
    `resource_files?id=eq.${fileId}`,
    {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: JSON.stringify({
        detected_mime_type: detected.mimeType,
        file_format: detected.fileFormat,
      }),
    },
  );
  await supabaseRequest<unknown>(
    env,
    `resources?id=eq.${context.resource.id}`,
    {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: JSON.stringify({ file_format: detected.fileFormat }),
    },
  );

  const job: ValidationJob = {
    fileId,
    resourceId: context.resource.id,
    storageKey: context.file.storage_key,
    detectedMimeType: detected.mimeType,
    sizeBytes: object.size,
  };
  await env.VALIDATION_QUEUE.send(job);
  return json(
    {
      fileId,
      validationStatus: 'pending',
      moderationStatus: 'pending',
    },
    202,
  );
}

async function processValidationJob(
  job: ValidationJob,
  env: Env,
): Promise<void> {
  const object = await env.BUCKET.get(job.storageKey);
  if (!object) throw new Error('quarantined_object_missing');

  const result = await env.VALIDATION_SERVICE.fetch(
    new Request('https://validation.internal/validate', {
      method: 'POST',
      headers: {
        'Content-Type': job.detectedMimeType,
        'X-Resource-Id': job.resourceId,
        'X-Resource-File-Id': job.fileId,
        'X-Expected-Size': String(job.sizeBytes),
      },
      body: object.body,
    }),
  );
  if (!result.ok) throw new Error('validation_service_failed');
  const verdict = (await result.json()) as {
    verdict?: string;
    sha256Hash?: string;
  };
  if (!verdict.sha256Hash || !/^[a-f0-9]{64}$/.test(verdict.sha256Hash)) {
    throw new Error('validation_hash_missing');
  }
  const validationStatus = verdict.verdict === 'clean' ? 'approved' : 'rejected';
  await supabaseRequest<unknown>(
    env,
    `resource_files?id=eq.${job.fileId}`,
    {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: JSON.stringify({
        validation_status: validationStatus,
        sha256_hash: verdict.sha256Hash,
        ...(validationStatus === 'rejected'
          ? { moderation_status: 'rejected' }
          : {}),
      }),
    },
  );
}

async function enqueueValidation(env: Env, context: FileContext): Promise<void> {
  if (!context.file.detected_mime_type) {
    throw new HttpError(409, 'file_validation_metadata_missing');
  }
  await env.VALIDATION_QUEUE.send({
    fileId: context.file.id,
    resourceId: context.resource.id,
    storageKey: context.file.storage_key,
    detectedMimeType: context.file.detected_mime_type,
    sizeBytes: context.file.size_bytes,
  });
}

async function loadFileContext(
  env: Env,
  fileId: string,
): Promise<FileContext> {
  const files = await supabaseRequest<ResourceFileRow[]>(
    env,
    `resource_files?id=eq.${fileId}&select=id,resource_version_id,storage_key,original_filename,detected_mime_type,declared_mime_type,size_bytes,sha256_hash,visibility,moderation_status,validation_status`,
  );
  const file = files[0];
  if (!file) throw new HttpError(404, 'file_not_found');

  const versions = await supabaseRequest<ResourceVersionRow[]>(
    env,
    `resource_versions?id=eq.${file.resource_version_id}&select=id,version_number,resource_id`,
  );
  const version = versions[0];
  if (!version?.resource_id) throw new HttpError(404, 'resource_not_found');
  const resource = await loadResource(env, version.resource_id);
  return { file, resource };
}

async function loadResource(env: Env, resourceId: string): Promise<ResourceRow> {
  const rows = await supabaseRequest<ResourceRow[]>(
    env,
    `resources?id=eq.${resourceId}&select=id,owner_id,visibility,status,moderation_status,is_flagged,current_version,licence_id`,
  );
  if (!rows[0]) throw new HttpError(404, 'resource_not_found');
  return rows[0];
}

function toFileAccessRecord(context: FileContext): FileAccessRecord {
  return {
    visibility: context.file.visibility,
    moderation_status: context.file.moderation_status,
    validation_status: context.file.validation_status,
    resource: context.resource,
  };
}

async function requireActor(request: Request, env: Env): Promise<SupabaseUser> {
  const actor = await optionalActor(request, env);
  if (!actor) throw new HttpError(401, 'authentication_required');
  return actor;
}

async function optionalActor(
  request: Request,
  env: Env,
): Promise<SupabaseUser | null> {
  const authorization = request.headers.get('authorization');
  if (!authorization) return null;
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match) throw new HttpError(401, 'invalid_authorization');

  const response = await fetch(
    `${env.SUPABASE_URL.replace(/\/+$/, '')}/auth/v1/user`,
    {
    headers: {
      apikey: env.SUPABASE_ANON_KEY,
      Authorization: `Bearer ${match[1]}`,
    },
    },
  );
  if (response.status === 401 || response.status === 403) {
    throw new HttpError(401, 'invalid_authorization');
  }
  if (!response.ok) throw new HttpError(502, 'identity_service_unavailable');
  const user = (await response.json()) as SupabaseUser;
  if (!user.id || !uuidPattern.test(user.id)) {
    throw new HttpError(401, 'invalid_authorization');
  }
  return user;
}

async function loadActorRole(env: Env, userId: string): Promise<string> {
  const rows = await supabaseRequest<ProfileRow[]>(
    env,
    `profiles?id=eq.${parseUuid(userId)}&select=role`,
  );
  return rows[0]?.role ?? 'student';
}

async function readBoundedBody(
  request: Request,
  maxBytes: number,
  declaredLength?: number,
): Promise<Uint8Array> {
  if (!request.body) throw new HttpError(400, 'file_body_required');
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (
        total > maxBytes ||
        (declaredLength != null && total > declaredLength)
      ) {
        await reader.cancel();
        throw new HttpError(413, 'file_too_large');
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  if (declaredLength != null && total !== declaredLength) {
    throw new HttpError(400, 'content_length_mismatch');
  }
  const bytes = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return bytes;
}

async function readJson(
  request: Request,
  maxBytes: number,
): Promise<Record<string, unknown>> {
  const contentLengthHeader = request.headers.get('content-length');
  const contentLength = contentLengthHeader == null
    ? undefined
    : Number(contentLengthHeader);
  if (
    contentLength != null &&
    (!Number.isSafeInteger(contentLength) || contentLength < 0)
  ) {
    throw new HttpError(400, 'invalid_content_length');
  }
  if (contentLength != null && contentLength > maxBytes) {
    throw new HttpError(413, 'request_too_large');
  }
  let bytes: Uint8Array;
  try {
    bytes = await readBoundedBody(request, maxBytes, contentLength);
  } catch (error) {
    if (error instanceof HttpError) throw error;
    throw new HttpError(400, 'invalid_json');
  }
  let value: unknown;
  try {
    value = JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    throw new HttpError(400, 'invalid_json');
  }
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new HttpError(400, 'invalid_json');
  }
  return value as Record<string, unknown>;
}

function configuredUploadLimit(env: Env): number {
  const configured = Number(env.MAX_UPLOAD_BYTES ?? MAX_UPLOAD_BYTES);
  if (!Number.isSafeInteger(configured) || configured < 1) {
    throw new HttpError(503, 'upload_configuration_invalid');
  }
  return Math.min(configured, MAX_UPLOAD_BYTES);
}

function parseUuid(value: string): string {
  if (!uuidPattern.test(value)) throw new HttpError(400, 'invalid_identifier');
  return value;
}

function nullableUuid(value: unknown): string | null {
  if (value == null || value === '') return null;
  if (typeof value !== 'string' || !uuidPattern.test(value)) {
    throw new HttpError(400, 'invalid_taxonomy_identifier');
  }
  return value;
}

function parseVisibility(value: unknown): 'public' | 'private' {
  if (value !== 'public' && value !== 'private') {
    throw new HttpError(400, 'invalid_visibility');
  }
  return value;
}

function boundedString(
  value: unknown,
  minLength: number,
  maxLength: number,
  errorCode: string,
): string {
  if (typeof value !== 'string') throw new HttpError(400, errorCode);
  const normalized = value.trim();
  if (normalized.length < minLength || normalized.length > maxLength) {
    throw new HttpError(400, errorCode);
  }
  return normalized;
}

function boundedOptionalString(value: unknown, maxLength: number): string | null {
  if (value == null || value === '') return null;
  return boundedString(value, 1, maxLength, 'invalid_metadata');
}

function parseDeclaredMimeType(value: unknown): string {
  if (
    typeof value !== 'string' ||
    !['application/pdf', 'image/jpeg', 'image/png'].includes(value.trim().toLowerCase())
  ) {
    throw new HttpError(415, 'unsupported_mime');
  }
  return value.trim().toLowerCase();
}

async function signR2Url(
  env: Env,
  storageKey: string,
  method: 'PUT' | 'GET',
  filename: string | null = null,
  contentType?: string,
  contentLength?: number,
): Promise<string> {
  if (
    !env.R2_ACCOUNT_ID ||
    !env.R2_BUCKET_NAME ||
    !env.R2_ACCESS_KEY_ID ||
    !env.R2_SECRET_ACCESS_KEY
  ) {
    throw new HttpError(503, 'storage_signing_unavailable');
  }
  const bucketPath = encodeURIComponent(env.R2_BUCKET_NAME);
  const objectPath = storageKey.split('/').map(encodeURIComponent).join('/');
  const url = new URL(
    `https://${env.R2_ACCOUNT_ID}.r2.cloudflarestorage.com/${bucketPath}/${objectPath}`,
  );
  url.searchParams.set('X-Amz-Expires', String(signedUrlLifetimeSeconds));
  if (filename) {
    url.searchParams.set(
      'response-content-disposition',
      `attachment; filename="${filename.replace(/["\\;]/g, '_')}"`,
    );
  }

  const signer = new AwsV4Signer({
    url: url.toString(),
    method,
    accessKeyId: env.R2_ACCESS_KEY_ID,
    secretAccessKey: env.R2_SECRET_ACCESS_KEY,
    service: 's3',
    region: 'auto',
    signQuery: true,
    headers: {
      ...(contentType ? { 'Content-Type': contentType } : {}),
      ...(contentLength != null
        ? { 'Content-Length': String(contentLength) }
        : {}),
    },
    allHeaders: true,
  });
  const signed = await signer.sign();
  return signed.url.toString();
}

async function supabaseRequest<T>(
  env: Env,
  path: string,
  init: RequestInit = {},
): Promise<T> {
  if (
    !env.SUPABASE_URL ||
    !env.SUPABASE_ANON_KEY ||
    !env.SUPABASE_SERVICE_ROLE_KEY
  ) {
    throw new HttpError(503, 'storage_service_not_configured');
  }
  const headers = new Headers(init.headers);
  headers.set('apikey', env.SUPABASE_SERVICE_ROLE_KEY);
  headers.set('Authorization', `Bearer ${env.SUPABASE_SERVICE_ROLE_KEY}`);
  headers.set('Accept', 'application/json');
  if (init.body != null && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json');
  }

  const response = await fetch(
    `${env.SUPABASE_URL.replace(/\/+$/, '')}/rest/v1/${path}`,
    { ...init, headers },
  );
  if (!response.ok) {
    throw new HttpError(
      response.status === 404 ? 404 : 502,
      response.status === 404 ? 'database_record_not_found' : 'database_service_unavailable',
    );
  }
  if (response.status === 204) return undefined as T;
  const text = await response.text();
  if (!text) return undefined as T;
  try {
    return JSON.parse(text) as T;
  } catch {
    throw new HttpError(502, 'database_response_invalid');
  }
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Cache-Control': 'no-store',
      'Content-Type': 'application/json; charset=utf-8',
      'X-Content-Type-Options': 'nosniff',
    },
  });
}

function withCors(
  response: Response,
  request: Request,
  env: Env,
): Response {
  const headers = new Headers(response.headers);
  const origin = request.headers.get('origin');
  if (origin && origin === env.CORS_ORIGIN) {
    headers.set('Access-Control-Allow-Origin', origin);
    headers.set('Vary', 'Origin');
  }
  headers.set('Access-Control-Allow-Methods', 'GET,POST,OPTIONS');
  headers.set(
    'Access-Control-Allow-Headers',
    'Authorization,Content-Type',
  );
  headers.set('Access-Control-Max-Age', '600');
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}
