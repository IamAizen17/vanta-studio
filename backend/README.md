# VANTA STUDIO API

This directory is the Vercel API project. Set the Vercel project root to `backend`. It runs on Node.js 22 and uses native Node APIs with no runtime npm dependencies.

## API routes

| Method | Path | Authentication | Purpose |
|---|---|---|---|
| GET | `/api/v1/health` | Public | Liveness check. |
| GET | `/api/v1/me` | Supabase session | Returns the verified user and profile. |
| PATCH | `/api/v1/me` | Supabase session | Updates only display name and HTTPS avatar URL. |
| POST | `/api/v1/activity` | Supabase session | Records at most one active-user event per UTC day. |
| GET | `/api/v1/usage` | Supabase session | Returns subscription and usage information. |
| GET | `/api/v1/models` | Supabase session | Lists the private AI model catalogue. |
| POST | `/api/v1/models/download` | Supabase session | Authorizes a model download and returns a five-minute R2 signed URL. |
| GET | `/api/v1/admin/overview` | Supabase session + database admin role | Returns aggregate account and usage analytics. |
| GET | `/api/v1/admin/audit` | Supabase session + database admin role | Returns paginated administrative audit records. |

Protected requests use `Authorization: Bearer <supabase-access-token>`. The API verifies each token with Supabase Auth. It never trusts client-supplied user IDs, roles, plans, subscriptions or quotas. Admin operations and model-download authorization repeat permission checks inside PostgreSQL. The service-role key is server-only.

Profile updates accept only `display_name` and `avatar_url`. Display names are trimmed and limited to 80 Unicode characters. Avatar URLs must be HTTPS and cannot contain embedded credentials. The caller's access token is forwarded to PostgREST so RLS and column grants remain the authorization boundary.

## Supabase database

Apply migrations from the repository root:

```sh
supabase --workdir backend login
supabase --workdir backend link --project-ref YOUR_PROJECT_REF
supabase --workdir backend db push
```

Review migrations before production deployment. The migrations create:

- `profiles`: one profile per Auth user, with a database-controlled `user` or `admin` role.
- `subscriptions`: one Free/Pro entitlement record per user.
- `daily_usage` and `usage_events`: usage counters and analytics events.
- `admin_audit_logs`: restricted administrative audit records.
- `ai_models`: private ONNX model catalogue, object keys, versions, entitlement flags and integrity metadata.
- `model_download_events`: server-recorded model download authorizations.

Auth triggers create profile and Free subscription rows for new accounts, backfill existing Auth users and synchronize profile email. RLS prevents users from changing their role, subscription or usage records. `authorize_model_download` is executable only by `service_role`; it checks account existence, model availability and any Pro requirement inside PostgreSQL before returning the private object metadata. The integrity migration prevents a model from being marked available without both a positive file size and a SHA-256 digest.

To promote the first administrator, obtain the user's UUID from Supabase Authentication and run this statement in the SQL editor as the project owner:

```sql
update public.profiles
set role = 'admin'
where id = 'AUTH_USER_UUID';
```

Never expose role assignment as a public API or accept role claims from user-editable metadata.

## Vercel environment variables

Set these in Vercel Project Settings for Preview and Production:

| Variable | Required for | Purpose |
|---|---|---|
| `SUPABASE_URL` | All protected routes | Supabase project URL. |
| `SUPABASE_ANON_KEY` | All protected routes | Supabase publishable/anon key used with the caller's token. |
| `SUPABASE_SERVICE_ROLE_KEY` | Admin and model APIs | Server-only database access for protected RPCs and catalogue reads. |
| `R2_ACCOUNT_ID` | Model downloads | Cloudflare account ID for the R2 S3-compatible endpoint. |
| `R2_ACCESS_KEY_ID` | Model downloads | R2 S3-compatible access key with read access to the model bucket. |
| `R2_SECRET_ACCESS_KEY` | Model downloads | Matching R2 secret access key. |
| `R2_BUCKET` | Model downloads | Private bucket name, `vanta-models`. |

Use an R2 S3-compatible credential scoped to read objects from the model bucket. Keep the service-role key and R2 credentials only in Vercel. Never put them in the iOS app, source control, build settings or public environment variables. Keep Preview and Production credentials separate.

## iOS authentication setup

The iOS target uses the Supabase Swift SDK for email/password authentication, Google OAuth, Sign in with Apple, session persistence, refresh and sign-out. Configure these build settings for the `VANTAStudio` app target, either directly in Xcode or through a private, untracked xcconfig:

| Build setting | Value |
|---|---|
| `VANTA_SUPABASE_URL` | Your Supabase project URL. |
| `VANTA_SUPABASE_ANON_KEY` | Your Supabase publishable/anon key only. |
| `VANTA_API_BASE_URL` | The deployed Vercel API origin, without an `/api` suffix. |

The app registers `vanta://auth-callback`. Add this exact URL to Supabase Authentication's allowed redirect URLs. Configure Google OAuth credentials in Supabase. For Apple, enable Sign in with Apple for the app's bundle identifier and configure the Apple provider in Supabase. Apple Developer signing and capability configuration are required for device distribution. The Supabase service-role key and R2 credentials must never be embedded in the app.

Email/password sign-up and sign-in are handled by Supabase Auth. Password-recovery UI is not included in this milestone. For production email confirmation and future recovery messages, configure Resend as Supabase Auth's custom SMTP provider, verify the sending domain and configure the sender address. Do not send authentication emails directly from the iOS app.

## AI model catalogue and R2 downloads

The initial model catalogue contains:

| Model ID | File | Feature | Precision | Scale |
|---|---|---|---|---|
| `glide_x2_half` | `Glide-x2-half.v1.onnx` | Frame interpolation | FP16 | 2× |
| `compact_general_x4` | `Compact-general-x4.fp32.onnx` | Upscaling | FP32 | 4× |

Expected private R2 object keys:

- `models/frame-interpolation/Glide-x2-half.v1.onnx`
- `models/upscaling/Compact-general-x4.fp32.onnx`

Both catalogue rows start with `is_available = false` and `requires_pro = false`. Model access currently requires a signed-in account, not a Pro subscription. Once the model files are provided, upload each binary to its exact object key, calculate its byte size and SHA-256 digest, update `size_bytes` and `sha256`, then set `is_available = true` through an authorized database-owner workflow. Do not publish a model until both integrity values have been checked against the uploaded binary.

The iOS app requests a short-lived signed URL from Vercel and downloads the binary directly from private R2. Model bytes do not pass through Vercel. The app checks the model ID, version, filename, size and SHA-256 digest before atomically installing the file in Application Support. A missing checksum or size blocks installation.

## Offline-first boundary

Local Files/Photos import, media inspection, NOVA compression, export, playback, history and library management do not require an account or network connection. Login is required for AI model catalogue access, downloads and AI features. The downloaded models are intended for on-device inference; downloading them does not mean the inference pipeline is enabled yet.

## Out of scope

This phase does not include cloud rendering, cloud compression, remote AI inference, payment processing or background workers. Payment-provider selection and billing are deferred. Vercel is used for short API requests, authentication, authorization and signed URL generation, not long-running media processing.

## Development and verification

```sh
cd backend
npm test
```

The Node test suite uses the built-in test runner and mocked upstream HTTP calls. It does not require production credentials. GitHub Actions also runs JavaScript syntax checks, migration structural/security checks and the iOS Simulator build/tests.