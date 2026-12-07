# Cloudflare R2 storage service

This Worker authorizes uploads and downloads for a private R2 bucket. Uploads
and approved downloads use five-minute, SigV4-presigned R2 URLs generated with
`aws4fetch`; object keys and R2 credentials are never sent to client apps.

## Routes

- `POST /v1/resources` — contributor/educator/admin creates pending metadata.
- `POST /v1/resources/:id/files` — authenticated upload intent. Checks the
  contributor's role, visibility, declared MIME and requested size, then creates
  a random quarantine key and a short-lived presigned `PUT`.
- `POST /v1/files/:id/upload-url` — owner/moderator can request a replacement
  upload URL after an interrupted transfer.
- `POST /v1/files/:id/complete-upload` — checks the R2 object's actual size and
  magic bytes against its declared MIME type before queueing validation.
- `POST /v1/resources/:id/withdraw` — owner or moderator withdraws a resource.
- `GET /v1/files/:id/access` — authorizes a public or private download and
  returns a five-minute presigned R2 `GET`.
- `POST /v1/files/:id/retry-validation` — owner/moderator requeues a failed
  asynchronous validation attempt.

Public content is served only when the resource is published, approved,
unflagged, and the file is public and validated/approved. Private content needs
an authenticated owner or moderator/admin and a validated file. These checks
are performed before each signed URL is issued. A previously issued URL remains
valid until its five-minute expiry, even if moderation or visibility changes;
never cache or log signed URLs. Download rows count authorized URL issuance
(not confirmed byte-for-byte transfer completion).

## Validation and heavy processing

The request Worker accepts only PDF, JPEG and PNG MIME declarations, enforces a
20 MiB cap on requested and actual size, and verifies the uploaded object's
magic bytes on completion. Files remain private in a random quarantine key with
pending validation/moderation metadata. **A successful upload or scan never
publishes a resource.**

Validation jobs go through `global-study-validation`. Its consumer streams the
quarantined object over the private `VALIDATION_SERVICE` binding to the
separately deployed `global-study-validation-service`. The service must return
JSON containing `verdict` (`clean` or another value) and the verified
lowercase `sha256Hash`. Malware scanning, PDF text extraction,
preview/thumbnail generation, and SHA-256 duplicate indexing belong in that
service or downstream queues because they can exceed Worker CPU/memory limits.
A clean result only marks the file validated; moderation must still approve
both the file and resource before public access. Configure a dead-letter queue
and alert on retries; without the validation service the queue fails closed.

## Local setup and deployment

1. Copy `wrangler.toml.example` to `wrangler.toml`, then set the account, private
   bucket, queue, and validation service names.
2. Set `SUPABASE_SERVICE_ROLE_KEY`, `R2_ACCESS_KEY_ID`, and
   `R2_SECRET_ACCESS_KEY` using `wrangler secret put`. `.env.example` is a
   placeholder reference only; never commit real secrets or put secrets in
   `[vars]`.
3. Configure R2 CORS to allow the app origin to send `PUT` with `Content-Type`.
   Create the bucket/queues, deploy the validation service, then deploy this
   Worker. Configure the app's `STORAGE_WORKER_URL` with the Worker origin.

`MAX_UPLOAD_BYTES`, `CORS_ORIGIN`, `R2_ACCOUNT_ID`, and `R2_BUCKET_NAME` are
non-secret deployment settings. Do not log authorization headers, signed
query URLs, file contents, or object keys.
