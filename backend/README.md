# VANTA STUDIO API

This directory is the Vercel project root for VANTA STUDIO's trusted API. Deploy it as a separate Vercel project and set its Root Directory to `backend`.

## Runtime

- Node.js 20 or later.
- Vercel Node.js Functions.
- No runtime dependencies are required by the initial API.
- Run local unit tests with `npm test`.

## Endpoints

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/v1/health` | Public liveness check. Does not expose dependency configuration. |
| GET | `/api/v1/me` | Validates the supplied Supabase access token and returns the verified user ID and email. |

Protected requests use:

```http
Authorization: Bearer <supabase-access-token>
```

The API verifies the token by calling Supabase Auth's `/auth/v1/user` endpoint. It does not trust client-supplied user IDs, roles, subscription flags or quota values. User metadata is deliberately not returned as authorization data.

## Vercel environment variables

Configure these in Vercel Project Settings for Preview and Production as appropriate:

- `SUPABASE_URL`: Supabase project URL.
- `SUPABASE_ANON_KEY`: Supabase publishable/anon key. This is not the service-role key.

Never add real credentials to this repository or the iOS app. Do not configure a Supabase service-role key until a server endpoint has a concrete, reviewed need for it.

## Deployment

1. Create a Vercel project linked to this repository.
2. Set the project's Root Directory to `backend`.
3. Add the environment variables above when the Supabase project is provisioned.
4. Deploy and verify `/api/v1/health`.
5. After Supabase Auth is configured, verify `/api/v1/me` with a real user access token and an expired token.

The backend is intentionally separate from the iOS build. It does not participate in local import, inspection, compression, export or library operations.

## Offline-first boundary

The app must keep local media workflows independent of this API. A network or Vercel outage must not prevent local Files/Photos imports, media inspection, NOVA local compression, export, playback or local library management. Authentication and remote capabilities may be unavailable offline; the local workspace remains usable.

## Not implemented yet

- Apple, Google and email sign-in flows.
- Database schema, Row Level Security and profile persistence.
- Billing, entitlement and quota enforcement.
- Admin authorization and audit logging.
- Cloud upload signing, storage, render orchestration and workers.
- AI provider/model proxying.

Do not expose a protected feature in the app until its server-side authorization and failure behaviour are implemented and tested.
