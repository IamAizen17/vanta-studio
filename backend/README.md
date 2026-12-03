# VANTA STUDIO API

Set the Vercel project root to `backend`. The API runs on Node.js 22 and uses native Node APIs with no runtime npm dependencies.

## Routes

| Method | Path | Authentication | Purpose |
|---|---|---|---|
| GET | `/api/v1/health` | Public | Liveness check |
| GET | `/api/v1/me` | Supabase session | Verified account profile |
| PATCH | `/api/v1/me` | Supabase session | Self-service profile update |
| GET | `/api/v1/usage` | Supabase session | Subscription and usage |
| GET | `/api/v1/models` | Supabase session | Private model catalogue |
| GET | `/api/v1/models/license` | Supabase session | Signed 72-hour model-access lease |
| POST | `/api/v1/models/download` | Supabase session + SQL entitlement check | Five-minute R2 signed URL |
| GET | `/api/v1/admin/overview` | Admin | Aggregate account analytics |
| GET | `/api/v1/admin/audit` | Admin | Administrative audit records |

The API verifies Supabase bearer tokens and never trusts client-supplied user IDs, roles, plans or subscriptions. Service-role credentials remain server-side. The active iOS milestone uses the profile, usage and admin routes; model catalogue, licensing and download routes are retained but deferred and are not called by the current app target.

## Model access licensing

The API issues a compact Ed25519-signed token containing the account subject, role, issue time, expiry, licence ID and allowed model IDs. The app verifies the signature using the embedded 32-byte Ed25519 public key and stores the signed licence in Keychain.

The offline lease lasts at most 72 hours. For Pro accounts, its expiry is capped at the subscription's server-side `current_period_end`; it never adds time to a subscription. On reconnect, the app obtains a new server-signed licence. Free models remain available after Pro expires. Special model entitlements are one-time per-account grants and remain active until revoked for refund, chargeback or an administrator action. Admins bypass all model tiers server-side and receive all currently available model IDs.

Generate a keypair in a secure environment:

```sh
openssl genpkey -algorithm Ed25519 -out model-license-private.pem
openssl pkey -in model-license-private.pem -pubout -out model-license-public.pem
openssl pkey -pubin -in model-license-public.pem -outform DER | tail -c 32 | base64 | tr -d '\\n'
```

Store the PEM private key only in the Vercel environment variable `MODEL_LICENSE_PRIVATE_KEY`. Set the final command output as the iOS build setting `VANTA_MODEL_LICENSE_PUBLIC_KEY`. Never commit the private key. A key rotation requires a coordinated app release that trusts the replacement public key.

## Environment variables

Vercel:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`
- `R2_ACCOUNT_ID`
- `R2_ACCESS_KEY_ID`
- `R2_SECRET_ACCESS_KEY`
- `R2_BUCKET=vanta-models`
- `MODEL_LICENSE_PRIVATE_KEY` (deferred; not required for the current app milestone)

iOS build settings:

- `VANTA_SUPABASE_URL`
- `VANTA_SUPABASE_ANON_KEY`
- `VANTA_API_BASE_URL`

Never put the Supabase service-role key, R2 secret or Ed25519 private key in the iOS app.

## Database

Apply the core authentication/account migrations from the repository root:

```sh
supabase --workdir backend login
supabase --workdir backend link --project-ref YOUR_PROJECT_REF
supabase --workdir backend migration up
```

For the current milestone, apply migrations `202612030001_initial_schema.sql` and `202612030002_account_activity.sql`. Migrations `202612030003` through `202612030007` belong to the deferred AI model catalogue/licensing system and should not be applied until that feature is scheduled again. The retained model download RPC checks account role and entitlement on every download; licence claims are derived from the database, not client input.

Promote an administrator manually in Supabase SQL Editor:

```sql
update public.profiles set role = 'admin' where id = 'AUTH_USER_UUID';
```

Special entitlements are granted per model by a trusted administrator/database-owner workflow. Do not expose role or entitlement mutation through public client APIs.

## Deferred: model catalogue and ONNX Runtime processing

The model API, licensing, R2 distribution, migrations and binaries are retained for a later milestone. They are not part of the active iOS application build or current authentication rollout. Do not configure model secrets or publish models during the current milestone.


The catalogue defines eight planned models: GLIDE x2, Compact General x4, Real-ESRGAN Anime Video V3, Real-ESRGAN General x4 V3, Real-ESRGAN General WDN x4 V3, RIFE v4.26, ISNet Anime Segmentation and Lift Detect.

The committed `Archive.zip` was inspected by CI. It contains exactly two model binaries:

| Model | Source bytes | SHA-256 |
|---|---:|---|
| GLIDE x2 | 10,587,472 | `0988ca37b5e83f3a27a955c5982abb9fee0bc7d9c2630863c7fc5bb555ca586e` |
| Compact General x4 | 4,868,770 | `22f185cc5fbb73d6dcd57c9727024d5b361883b07517e85334f8452d9455cadf` |

The model-processing workflow safely extracts the archive, validates ONNX graphs, normalizes FP16 graph inputs and outputs through explicit Cast nodes, converts compatible graphs to optimized ONNX Runtime `.ort` files using the official ORT conversion tool, loads each optimized file in the CPU runtime, and attempts a sample inference. Both the original ONNX and optimized ORT files plus a manifest are bundled into the IPA.

The app integrates the official ONNX Runtime Objective-C API through the pinned CocoaPods dependency `onnxruntime-objc` and a Swift bridging header. It enables the Core ML execution provider when available and retains the CPU execution provider as fallback for unsupported operators such as parts of GLIDE's graph. This avoids forcing the graph through an incomplete ONNX-to-Core-ML translator. The AI Playground currently supports image tensors and two-frame interpolation tensors when the model input metadata matches those layouts.

The other six named models are catalogue metadata only. Their binaries are not present in `Archive.zip` and are not included in this IPA. They remain unavailable until their actual files are supplied and their runtime input/output contracts are validated.

Migrations `202612030006_bundled_models.sql` and `202612030007_ort_catalogue.sql` add bundled-model licence grants and the ORT catalogue format. Apply all migrations before testing signed model access.

Current tier mapping remains provisional pending final confirmation:

- Free: GLIDE x2, Compact General x4, Anime Video V3, General x4 V3 and Lift Detect.
- Pro: General WDN x4 V3 and RIFE v4.26.
- Special one-time entitlement: ISNet Anime Segmentation.
- Admin: all available or bundled models.

The archive currently supplies only GLIDE x2 and Compact General x4, both assigned Free for the beta.

## R2 catalogue publishing

The app supports private R2 model downloads using five-minute signed URLs. Optimized ORT model files are uploaded directly as single `.ort` objects. iOS verifies file identity, version, size and SHA-256 before installing the file into Application Support.

The model IPA workflow includes an opt-in R2 publishing step. It is disabled unless the GitHub Actions secret `ENABLE_R2_MODEL_PUBLISH` is set to `true`. Configure these protected Actions secrets before enabling it:

- `R2_ACCOUNT_ID`
- `R2_PUBLISH_ACCESS_KEY_ID`
- `R2_PUBLISH_SECRET_ACCESS_KEY`
- `R2_BUCKET` (defaults to `vanta-models`)
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

Use a dedicated R2 publishing key scoped to the `vanta-models` bucket with object write permission. Keep the separate Vercel R2 credentials read-only. The publisher uploads each validated ORT model to private R2 and updates its Supabase catalogue row only after the upload succeeds. Do not enable this step until migrations 006 and 007 have been applied and the target Supabase project and R2 bucket are configured.

## R2 downloads and offline boundary

Model bytes download directly from private R2 using a five-minute signed URL. Vercel does not proxy model binaries. iOS verifies model ID, version, filename, size and SHA-256 before installation. A model cannot be enabled without a positive size, valid digest and supported runtime engine.

Local import, inspection, NOVA compression, export, playback, history and library remain usable without login. AI model access is deferred and is not exposed in the current app build. Expired entitlements lock model use but do not delete downloaded files. Offline revocation cannot take effect until a device reconnects. Client-side enforcement raises the cost of casual tampering but cannot be made unbreakable on a jailbroken device.

## Validation

Run `cd backend && npm test`. The test suite uses Node's built-in test runner and generated ephemeral Ed25519 keys. CI validates JavaScript syntax, migration structure, project configuration and the iOS Simulator build/tests. The model IPA workflow produces an unsigned IPA with the two optimized ORT models bundled. Live Supabase migrations, Vercel deployment, R2 publishing and device inference require external credentials and an iPhone test.
