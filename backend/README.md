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
| GET | `/api/v1/admin/overview` | Supabase bearer token + database admin role | Returns aggregate signup, subscription and recorded usage-event metrics for the last 30 days. |
| GET | `/api/v1/admin/audit` | Supabase bearer token + database admin role | Returns paginated administrative audit records. |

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
- Row Level Security policies that isolate user data and prevent users from promoting their own role or changing subscription/usage records.
- Auth triggers that provision profiles and Free subscription rows for new accounts, backfill existing Auth users, and keep profile email synchronized.
- `admin_overview(actor_id)`: aggregate analytics function executable only by the server's `service_role`; it independently verifies the actor's database role.
- `record_app_activity(actor_id)`: idempotent daily activity event used for active-account analytics; the actor ID is always taken from the verified Supabase session.
- `admin_audit_page(actor_id, page_size, page_offset)`: bounded, paginated audit read function with an independent SQL admin check.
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
| `SUPABASE_SERVICE_ROLE_KEY` | Admin API | Server-only database access for the protected analytics RPC. |

Use the service-role secret only in Vercel. Never put it in the iOS app, source control, build settings or a public environment variable. Do not share Preview and Production credentials.

## Authentication providers

Supabase Auth owns credential verification and OAuth exchange. The iOS app should use the official Supabase client SDK to sign in with Apple, Google or email, retain the session securely, refresh it through the SDK, and send the current access token to this API. Sign-out and password recovery are Auth SDK operations, not custom password-handling endpoints in Vercel.

Configure Apple and Google providers in Supabase Authentication, including their provider credentials and exact callback/redirect URLs. Register the app's URL scheme/universal-link redirect in both Supabase and the iOS app. Keep OAuth client secrets on the provider/Supabase side, never in the app.

For production email confirmation and password recovery, connect Resend as Supabase Auth's custom SMTP provider. Verify the sending domain in Resend and configure the sender address in Supabase Authentication email settings. Resend SMTP uses host `smtp.resend.com`, username `resend`, and the Resend API key as the SMTP password; use a supported TLS port such as 465 or 587. Configure Auth templates, confirmation behaviour and rate limits before public signup. Do not send auth emails directly from the iOS app.

## Offline-first boundary

The backend is not required for local Files/Photos import, media inspection, NOVA local compression, export, playback or local library management. Those features must remain usable without an account or network connection. Account, subscription, cloud and AI features may report that they are unavailable offline without blocking local workflows.

## Explicitly not enabled

This backend foundation does not yet run cloud encodes or AI inference. Vercel Functions are for short API requests and orchestration, not sustained FFmpeg/GPU workloads. The following require separate provider configuration and a worker/service design before they can be safely enabled:

- Apple/Google/email sign-in UI and session lifecycle in the iOS app.
- Resend SMTP activation and sender-domain verification.
- Billing provider webhook verification and subscription synchronization.
- Cloudflare R2 bucket, scoped upload/download signing and object lifecycle.
- Cloud render job queue, worker authentication, compute, cancellation and output delivery.
- AI provider integration and per-user cost/quota controls.
- Admin audit-write operations and support tooling.

Do not expose cloud/AI controls in the app until the corresponding worker, storage, authorization and failure-recovery paths are implemented and tested.

## Development and verification

```sh
cd backend
npm test
```

The test suite uses Node's built-in test runner and mocks upstream HTTP calls. It does not require production credentials. The GitHub Actions workflow also runs JavaScript syntax checks and this test suite.
