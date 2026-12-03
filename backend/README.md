# VANTA STUDIO API

This directory is the root of the separate Vercel backend project. Link the repository in Vercel and set **Root Directory** to `backend`. The backend is Node.js 22 and uses native Node APIs; there are no runtime npm dependencies.

## Implemented endpoints

| Method | Path | Authentication | Purpose |
|---|---|---|---|
| GET | `/api/v1/health` | Public | Liveness check. |
| GET | `/api/v1/me` | Supabase bearer token | Validates the session and returns the verified user and profile. |
| PATCH | `/api/v1/me` | Supabase bearer token | Updates only the caller's display name and HTTPS avatar URL. |
| POST | `/api/v1/activity` | Supabase bearer token | Records at most one authenticated active-user event per UTC day. |
| GET | `/api/v1/usage` | Supabase bearer token | Returns the caller's subscription and UTC-day usage counters. |
| GET | `/api/v1/models` | Supabase bearer token | Returns the private AI model catalogue for signed-in users. |
| POST | `/api/v1/models/download` | Supabase bearer token | Authorizes a model download and returns a five-minute Cloudflare R2 signed URL. |
| GET | `/api/v1/admin/overview` | Supabase bearer token + database admin role | Returns aggregate signup, subscription and recorded usage-event metrics for the last 30 days. |
| GET | `/api/v1/admin/audit` | Supabase bearer token + database admin role | Returns paginated administrative audit records. |
| GET | `/api/v1/models` | Supabase bearer token | Lists the private AI model catalogue and download availability. |
| POST | `/api/v1/models/download` | Supabase bearer token | Authorizes a model download and returns a five-minute R2 signed URL. |

Protected requests use:

```http
Authorization: Bearer <supabase-access-token>
```

Profile updates use `PATCH /api/v1/me` with a JSON object containing only `display_name` and/or `avatar_url`. Display names are trimmed and limited to 80 Unicode characters. Avatar URLs must be HTTPS and cannot contain embedded credentials. The caller's access token is forwarded to PostgREST, where the profile RLS policy and column grants remain the final authorization boundary.

Call `POST /api/v1/activity` after an authenticated app session starts. The API derives the account ID from the verified session; the database records no more than one `app_active` event per account per UTC day. Do not send activity events for offline local compression or other local-only workflows.

Administrators can request `GET /api/v1/admin/audit?limit=50&offset=0`. The page size is clamped in SQL and the audit function checks the caller's admin role independently of the API layer.

Every protected route validates the token against Supabase Auth's `/auth/v1/user` endpoint. The API never trusts a client-provided user ID, role, plan, subscription status or quota. Admin analytics perform a second role check inside a restricted PostgreSQL function. The service-role key is only used server-side and is never returned to the client.

Responses use JSON, `Cache-Control: no-store`, and stable error codes. Authentication-provider and database failures fail closed.

## Supabase schema

The migrations are in `supabase/migrations/`. They create:

- `profiles`: one profile per Auth user; role defaults to `user`.
- `subscriptions`: one subscription/entitlement record per user, defaulting to the Free plan.
- `daily_usage`: UTC-day counters for server-side cloud exports and AI jobs. Local-only imports are not sent to the backend.
- `usage_events`: server-recorded usage events for analytics.
- `admin_audit_logs`: restricted administrative audit records.
- `ai_models`: private model catalogue with version, precision, storage location, entitlement and integrity metadata.
- `model_download_events`: server-recorded model download authorizations.
- Row Level Security policies that isolate user data and prevent users from promoting their own role or changing subscription/usage records.
- Auth triggers that provision profiles and Free subscription rows for new accounts, backfill existing Auth users, and keep profile email synchronized.
- `admin_overview(actor_id)`: aggregate analytics function executable only by the server's `service_role`; it independently verifies the actor's database role.
- `record_app_activity(actor_id)`: idempotent daily activity event used for active-account analytics; the actor ID is always taken from the verified Supabase session.
- `admin_audit_page(actor_id, page_size, page_offset)`: bounded, paginated audit read function with an independent SQL admin check.
- `authorize_model_download(actor_id, requested_model_id)`: service-role-only authorization that checks the verified account, model availability and Pro entitlement before recording a download and returning its private R2 object key.
- Model downloads are signed server-side using Cloudflare R2's S3-compatible SigV4 protocol. The iOS app downloads directly from R2 and verifies the published SHA-256 checksum before installing the file.
- `ai_models`: server-managed catalogue for ONNX model versions, object keys, checksums, file sizes and availability. Client roles cannot read or modify model storage metadata directly.
- `model_download_events`: server-recorded download authorization events.
- `authorize_model_download(actor_id, requested_model_id)`: checks the authenticated account, model availability and any Pro requirement inside PostgreSQL before recording the download and returning the private object metadata.
- A partial unique index that prevents duplicate daily active-user events.

### Apply the migration

Install the Supabase CLI, then run from the repository root:

```sh
supabase --workdir backend login
supabase --workdir backend link --project-ref YOUR_PROJECT_REF
supabase --workdir backend db push
```

Review the migration in the Supabase SQL editor before production deployment. To promote the first administrator, obtain that user's UUID from Supabase Authentication and run this statement in the SQL editor as the project owner:

```sql
update public.profiles
set role = 'admin'
where id = 'AUTH_USER_UUID';
```

Do not expose role assignment as a public API. Do not accept role claims from user-editable metadata.

## Vercel environment variables

Set these in Vercel Project Settings for Preview and Production:

| Variable | Required | Purpose |
|---|---|---|
| `SUPABASE_URL` | Yes | Supabase project URL. |
| `SUPABASE_ANON_KEY` | Yes | Supabase publishable/anon key used with the caller's token. |
| `SUPABASE_SERVICE_ROLE_KEY` | Yes | Server-only access for admin analytics, model catalogue reads and download authorization. |
| `R2_ACCOUNT_ID` | Model downloads | Cloudflare account ID for the R2 S3-compatible endpoint. |
| `R2_ACCESS_KEY_ID` | Model downloads | R2 API token access key ID with read access to the model bucket. |
| `R2_SECRET_ACCESS_KEY` | Model downloads | Matching R2 secret access key. |
| `R2_BUCKET` | Model downloads | Private model bucket name. Defaults to `vanta-models`. |

Use the service-role secret and all R2 credentials only in Vercel. Never put them in the iOS app, source control, build settings or a public environment variable. Do not share Preview and Production credentials.

## Authentication providers

Supabase Auth owns credential verification, email confirmation, password recovery and OAuth exchange. Configure Apple and Google providers in Supabase Authentication, including provider credentials and exact callback/redirect URLs. Register the app's URL scheme/universal-link redirect in Supabase and the iOS app. Keep OAuth client secrets on the provider/Supabase side, never in the app.

For production email confirmation and password recovery, connect Resend as Supabase Auth's custom SMTP provider. Verify the sending domain in Resend and configure the sender address in Supabase Authentication email settings. Resend SMTP uses host `smtp.resend.com`, username `resend`, and the Resend API key as the SMTP password; use a supported TLS port such as 465 or 587. Configure Auth templates, confirmation behaviour and rate limits before public signup. Do not send auth emails directly from the iOS app.

## AI model catalogue and downloads

The initial catalogue contains these two ONNX models:

| Model ID | File | Feature | Precision | Scale |
|---|---|---|---|---|
| `glide_x2_half` | `Glide-x2-half.v1.onnx` | Frame interpolation | FP16 | 2x |
| `compact_general_x4` | `Compact-general-x4.fp32.onnx` | Upscaling | FP32 | 4x |

The expected private R2 object keys are `models/frame-interpolation/Glide-x2-half.v1.onnx` and `models/upscaling/Compact-general-x4.fp32.onnx`. Model files are not committed to Git. Catalogue rows start with `is_available = false`; after the files are uploaded, populate the exact byte size and SHA-256 digest, then set `is_available = true`. Migration 004 prevents a model from being enabled without both integrity values.

The catalogue endpoint requires a valid Supabase session. The download endpoint validates the same session, checks any Pro entitlement inside PostgreSQL, records the authorization and returns a short-lived signed R2 URL. The app downloads the bytes directly from R2, validates the SHA-256 digest and only then installs the model in Application Support. R2 credentials and object keys are never sent to the app.

## Offline-first boundary

The backend is not required for local Files/Photos import, media inspection, NOVA local compression, export, playback or local library management. Those features must remain usable without an account or network connection. AI model catalogue access and downloads require an authenticated account and network access. The on-device AI inference pipeline is not enabled yet; downloading a model does not imply that an AI processing tool is ready.

## Private AI model downloads

AI model binaries are stored in a private Cloudflare R2 bucket and are never committed to Git. The catalogue migration registers these initial models as unavailable until their binary files are uploaded and verified:

| Model ID | File | Feature | Precision | Scale |
|---|---|---|---|---|
| `glide_x2_half` | `Glide-x2-half.v1.onnx` | Frame interpolation | FP16 | 2× |
| `compact_general_x4` | `Compact-general-x4.fp32.onnx` | Upscaling | FP32 | 4× |

The database seed uses these object keys:

- `models/frame-interpolation/Glide-x2-half.v1.onnx`
- `models/upscaling/Compact-general-x4.fp32.onnx`

The model catalogue requires a valid Supabase session. The download endpoint accepts `POST /api/v1/models/download` with a JSON body containing `model_id` set to `glide_x2_half` or `compact_general_x4`. PostgreSQL re-checks account existence, model availability and any Pro entitlement before recording the download. Vercel then creates a five-minute AWS Signature V4 URL for the private R2 object. The app downloads directly from R2; large model bytes do not pass through Vercel.

Once the model files are supplied, upload them to the exact object keys above. Calculate SHA-256 and file size from the uploaded binaries, then update `size_bytes`, `sha256` and `is_available = true` for the corresponding `ai_models` rows using an authorized database-owner/admin workflow. Do not enable a model until the stored checksum and size have been verified against the source file. Model access currently requires login; both seed rows have `requires_pro = false`. This can be changed later without changing the download API.

The iOS client must verify the downloaded file's SHA-256 against the catalogue metadata before moving it into its permanent model directory. A missing checksum must be treated as not ready for production download, not as permission to skip verification.

## Explicitly not included

This phase does not implement cloud rendering, cloud compression, remote AI inference, payment processing or background workers. AI model inference is intended to run on the device after a verified model download. Local import, inspection, compression, export and library management remain usable without login or network access. Login is required for model catalogue access, model downloads and AI features.

## Development and verification

```sh
cd backend
npm test
```

The test suite uses Node's built-in test runner and mocks upstream HTTP calls. It does not require production credentials. The GitHub Actions workflow also runs JavaScript syntax checks and this test suite.
