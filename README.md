# Vanta Studio

**Local video compression and advanced encoding for iPhone and iPad.**

Vanta Studio is a native SwiftUI video workspace for local media inspection, compression, advanced encoding and export. It is designed as a creator-focused workstation rather than a basic file compressor.

> **Project status:** Beta 0.1.3 (build 7) is in active development. The app includes adaptive navigation, a local media library, video inspection, a review flow, preset profiles, Task history and export, and a native NOVA Engine B pipeline using AVFoundation and VideoToolbox. This update adds onboarding and brand motion improvements, a reversible seven-tap Developer Tools toggle, advanced bitrate/audio controls, a background execution lease, a persistent encoding recovery journal and Task recovery retry/restore actions. FFmpegKitNext v9.0.2 is selected as Engine A; the Swift adapter and Objective-C bridge are present, and a manual iOS XCFramework build workflow is available. Engine A remains unavailable until its native frameworks are built, linked and validated on device. Supabase Auth and backend account foundations are in place but still require live provider configuration and physical-device verification. AI inference/model downloads and cloud rendering remain deferred.

## Product goals

- Compress and transcode video locally.
- Expose advanced encoder controls only when supported by the selected engine/device.
- Keep local processing usable offline once required app components are available.
- Provide a persistent Task workspace for active jobs, history, imported media and recovery, plus presets and export history.
- Add downloadable on-device AI models for upscaling, frame interpolation, restoration and denoising.
- Offer optional Premium cloud rendering with one daily render entitlement.
- Provide a secure admin-only dashboard for aggregate product analytics and operational diagnostics.
- Deliver a polished adaptive SwiftUI experience on iPhone and iPad.

## Platform

- Native Swift and SwiftUI.
- Planned minimum deployment target: iOS 16.
- iPhone and iPad with purpose-built responsive layouts.
- iOS 26+ may use native Liquid Glass APIs where appropriate; earlier versions use compatible SwiftUI materials and custom treatments.
- GitHub Actions macOS runners for automated builds and tests.

## Visual identity

Deep graphite/AMOLED foundation with electric cyan, cobalt blue, teal, amber and restrained violet accents. Glass is reserved for floating controls, navigation and contextual surfaces. iPad uses a workstation layout with navigation sidebar, central preview/content and optional inspector.

Full specification: [docs/design.md](docs/design.md).

## Planned features

| Feature | Capability |
|---|---|
| Home | Local media import, recent activity and device information |
| Compressor | Preview, codec, container, resolution, quality and estimated output |
| Advanced Encoder | Custom video bitrate, AAC audio options and engine-specific execution mode; additional controls planned |
| Task | History, imported Library media, interrupted-job recovery, retry and recovery cleanup |
| Presets | Built-in General, WhatsApp Status and YouTube upload profiles; custom profiles planned |
| AI Studio | Deferred; model runtime is retained outside the active app target |
| Model Library | Deferred; catalogue, model files and distribution tooling are retained for a later milestone |
| Cloud Render | Deferred; no cloud rendering is active in this beta |
| History | Processing records and file-size comparisons |
| Settings | Account, appearance, storage, privacy and preferences |
| About | Patch notes, device information, app info, licences and library |
| Admin | Verified-admin analytics, management and diagnostics |

Features are planned until implemented and verified. AI and Cloud Render must not be represented as operational before their engines and services are deployed.

## Free and Premium

**Free**
- Core local compression and standard encoding.
- Standard presets.
- Advertisements.
- Basic customisation.
- AI enhancement is deferred from the current beta.

**Premium**
- Ad-free experience.
- Early access to beta features.
- Additional customisation.
- Premium features and presets when subscriptions are available.
- One cloud render per day.

Exact prices, billing periods and purchase flow are not defined. Whop is the intended payment-management service under consideration, but Apple App Store payment requirements must be reviewed before shipping digital subscriptions in the iOS app. Entitlements must be verified server-side.

## Technology choices

| Area | Planned technology |
|---|---|
| App | Swift, SwiftUI |
| Engine A | FFmpegKitNext 9.0.2, source-built iOS XCFrameworks with VideoToolbox; app-link validation runs in its dedicated workflow |
| Engine B | NOVA: native AVFoundation/VideoToolbox pipeline, active |
| Engine selection | User-selectable, capability-validated; no silent engine switching |
| Apple media APIs | AVFoundation, VideoToolbox, CoreMedia, CoreVideo where appropriate |
| AI | Core ML, Metal and Core Video, subject to compatibility |
| Authentication | Supabase Auth |
| Database | Supabase PostgreSQL |
| Email | Resend through trusted backend |
| Payments | Whop under App Store policy review |
| Source control | GitHub |
| CI | GitHub Actions on macOS |
| Cloud storage | Undecided; Cloudflare R2 is a candidate |
| Cloud workers | Undecided; persistent Render/VPS workers under evaluation |

### Engine and licensing gate

FFmpegKitNext is LGPL-3.0 by default; enabling GPL libraries changes the distribution obligations. The build workflow enables iOS VideoToolbox while keeping GPL and non-free libraries disabled. Engine A is not selectable until its generated native frameworks are linked and runtime capabilities are verified. NOVA remains available while Engine A is not linked, and the app does not silently switch engines after a failure. See [docs/ffmpeg-engine.md](docs/ffmpeg-engine.md) and [docs/engine.md](docs/engine.md).

## Architecture overview

### Local processing

1. User imports through Photos or Files.
2. Files imports use coordinated, bounded 1 MiB streaming copies with byte progress, cancellation and a staging file; Photos imports move an app-owned staging file into the library.
3. The local library preserves original user media and supports confirmed deletion of only VANTA-owned regular files. External paths and symbolic links are rejected.
4. Media inspector reads duration, display dimensions, nominal frame rate, video/audio codecs and audio-track details without loading the full video into memory; preview thumbnails are cached separately.
5. UI presents settings validated against actual engine capabilities.
6. Local engine adapter processes the job.
7. Output is finalized and verified.
8. Result is saved/exported and job metadata recorded.

### Cloud processing

1. Authenticated Pro user requests a render.
2. Backend atomically reserves daily quota and creates an idempotent job.
3. Client uploads to private object storage using a short-lived signed URL.
4. Persistent worker retrieves source and encodes.
5. Job status is updated and output stored.
6. Client receives a short-lived download URL.

Long encoding jobs must not run inside Supabase Edge Functions. Backend functions authorize, issue URLs and coordinate jobs; persistent workers execute encoding.

## Backend and data

A separate Vercel project lives in `backend/` (set that directory as the Vercel Root Directory). The iOS app includes Supabase email/password, Google OAuth and Sign in with Apple flows with Keychain-backed sessions. The backend validates access tokens and exposes profile, usage, activity and admin audit/analytics endpoints. Supabase migrations define profiles, subscriptions, usage and admin audit data with Row Level Security. Apply the migrations, configure OAuth/SMTP and Vercel environment values, and deploy the backend before treating live account services as operational. Billing and cloud rendering are not active. See [backend/README.md](backend/README.md) for deployment and environment setup.

Supabase is intended for accounts, profiles, entitlements, presets, job metadata, quotas, notifications and aggregate analytics. Row Level Security isolates user records. Admin role checks and privileged actions are enforced server-side.

Resend credentials, Supabase service-role keys, Whop secrets, storage credentials and worker secrets must never be embedded in the iOS app.

Original videos and local exports remain on device for local processing. Cloud rendering uploads selected media and must disclose this before upload.

## Repository map

```text
vanta-studio/
├── AGENTS.md
├── project.yml
├── VANTAStudio/
│   ├── App/
│   ├── Core/
│   │   ├── DesignSystem/
│   │   ├── Models/
│   │   └── Services/
│   └── Features/
│       ├── AIStudio/
│       ├── AppShell/
│       ├── Home/
│       ├── Import/
│       ├── Task/
│       └── Settings/
├── VANTAStudioTests/
├── .github/workflows/
├── docs/
├── task.md
└── README.md
```

Xcode project files are generated from `project.yml` with XcodeGen and are intentionally excluded from Git. The backend, workers and native encoding bridge remain future work.

## Development workflow

**All human and AI agents must read [AGENTS.md](AGENTS.md) before every task.** It is the mandatory operating contract for investigation, implementation, security, testing, task tracking and handoff.

The current integration was merged from `ui-encoder-013` into `main` through [PR #4](https://github.com/IamAizen17/vanta-studio/pull/4). Follow the active branch and PR recorded in `task.md`; do not merge without explicit owner approval.

Read [docs/workflow.md](docs/workflow.md) before contributing and [task.md](task.md) to identify current work. Update task tracking after every meaningful implementation.

## GitHub Actions

### Test Run

`.github/workflows/test-run.yml` validates the repository and runs the iOS Simulator XCTest suite on pushes to `main`/`backend-implementation`, pull requests targeting `main`, and manual dispatch. It uploads the test result bundle and Xcode log.

### Build iOS IPA

`.github/workflows/manual-ipa.yml` creates an unsigned iOS device archive and IPA. It supports manual dispatch with optional project/scheme/configuration inputs and a `[build-ipa]` commit-message trigger on `main`, `test-flight` and `backend-implementation`. The workflow validates the selected scheme and app bundle, verifies IPA ZIP integrity, records build metadata/SHA-256, and uploads downloadable artifacts.

**Important:** unsigned IPA is not TestFlight-ready and cannot be installed until signed with an appropriate Apple distribution or development identity and provisioning profile. Signing credentials are not stored in this repository.

To build from the current `test-flight` PR without merging:
1. Make a small, intentional commit on `test-flight`.
2. Include `[build-ipa]` in its commit message, for example `ci: [build-ipa] verify iOS archive`.
3. Open Actions and select the **Build iOS IPA** run created by that push.
4. Download the unsigned IPA artifact after the run succeeds.

The **Run workflow** button becomes available when the workflow file is present on the default branch. Until then, use the marked-push trigger. See [GitHub manual workflow instructions](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow).

## Current status and limitations

- The SwiftUI app target is defined in `project.yml`; an Xcode project is generated by XcodeGen during local setup and CI.
- Built-in encoding presets include Quality First, WhatsApp Status HD/Compatibility and YouTube 1080p/720p SDR profiles. Platform processing cannot be disabled; the WhatsApp resend workflow is experimental, and automatic Status splitting is not implemented.
- The local media library imports selected videos with coordinated, cancellable streaming Files copies, storage preflight and source preservation. Task now contains History, Library and Recovery sections. Imported media opens Review Media automatically; NOVA compression leads to a dedicated comparison/export screen with Photos auto-save, Files export and the native share sheet. Compression history and Storage Management are local-only. The current UI update still requires a fresh macOS CI build and physical-device regression pass.
- The Build FFmpeg Engine A workflow builds the pinned native frameworks, injects the generated local package into a temporary XcodeGen project, runs simulator tests and archives an unsigned device IPA. The package is not committed to the normal app target.
- Review the generated FFmpegKitNext dependency inventory, LGPL notices, source/relinking obligations and codec patent risks before distribution.
- Cloud storage and worker infrastructure are undecided.
- Whop/App Store purchase compatibility requires policy review.
- AI model catalogue and supported device matrix are not selected.
- iOS background execution is finite; job recovery is required.

See [docs/bugs-and-limitations.md](docs/bugs-and-limitations.md) and [task.md](task.md).

## Getting started

Requirements: macOS with Xcode 15 or later, XcodeGen and Python 3.

```bash
git clone https://github.com/IamAizen17/vanta-studio.git
cd vanta-studio
brew install xcodegen
python3 scripts/prepare-assets.py
xcodegen generate --spec project.yml
open VANTAStudio.xcodeproj
```

Select the shared `VANTAStudio` scheme and an iOS 16+ simulator or device. The generated project is not committed; regenerate it after changing `project.yml`.

The app icon and Home brand mark share one vector-drawn 1024 × 1024 design. `scripts/generate-brand-assets.swift` renders both PNGs with Core Graphics; `scripts/prepare-assets.py` validates the catalog manifests and generated images. The generated PNG copies are ignored by Git and recreated before XcodeGen. The current bundle identifier is `com.vantastudio.app`. Confirm the final identifier and ownership before App Store signing or release.

## Security principles

- Never commit credentials, certificates, provisioning profiles or private keys.
- Use server-side authorization for admin features, Premium entitlements and cloud quotas.
- Use RLS for user-owned records.
- Use short-lived signed URLs for cloud media.
- Validate media, presets and model files.
- Avoid logging raw media or secrets.
- Protect destructive actions and audit privileged admin operations.

## License

No project-wide license has been selected. Third-party notices and source/relinking obligations must be reviewed for each dependency before distribution.
- Standard compression uses the restored resolution-aware bitrate budget. YouTube profiles now include 1440p and 4K SDR upload targets; actual output resolution remains limited by source dimensions and encoder support.

