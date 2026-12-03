# VANTA STUDIO Task Board

This file is the working handoff and progress ledger for humans and AI coding agents.

**Product:** VANTA STUDIO  
**Target version:** Beta 0.1.3  
**Current phase:** UI polish, advanced encoder, FFmpeg Engine A build and local processing recovery  
**Working PR:** UI and encoder 0.1.3 (PR creation pending)  
**Working branch:** `ui-encoder-013`

## Status definitions

- **Backlog:** Planned, not ready.
- **Ready:** Scope and dependencies understood.
- **In Progress:** Actively being implemented.
- **Blocked:** Waiting on a decision, dependency or access.
- **Done:** Acceptance criteria met and checks passed.
- **Deferred:** Intentionally moved out of current scope.

Creating files is not sufficient to mark a task Done.

## Current milestone — Beta 0.1.3 UI and encoding

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| UI-013 | Onboarding and brand motion | In Progress | Animated Vanta mark, clearer onboarding copy, shared motion tokens, Reduce Motion support and smoother preset/dock transitions compile and pass current-head simulator tests. |
| UI-014 | Developer Tools toggle | In Progress | Seven version-row taps show Developer Tools; repeating the same gesture hides them. |
| ENG-014 | Advanced encoder controls | In Progress | User-selected video bitrate and AAC bitrate/audio inclusion are validated, reflected in estimates and passed to the active engine. |
| ENG-015 | FFmpeg Engine A | In Progress | Build pinned FFmpegKitNext v9.0.2 iOS XCFrameworks through the manual workflow. Inspect generated package manifest and link into the app only after product names, slices and linker dependencies are verified. Engine B NOVA remains active until Engine A passes device tests. |
| ENG-016 | Background worker and recovery journal | In Progress | Local encoding runs through a worker, requests are persisted atomically, iOS background execution time is requested, interrupted jobs are detected at launch and can be retried from Queue. Retries restart from the beginning. |
| QA-013 | Beta 0.1.3 validation | Ready | Validate workflow YAML/Bash, Swift parse, iOS Simulator build/tests, then exercise onboarding, navigation, encoder settings, background interruption and recovery on the iPhone 11. |

## Initial repository baseline

At initial inspection, the repository contained no Xcode project or app source. The current branch contains a SwiftUI app source tree, an XcodeGen project specification, a shared scheme definition and a media-library unit-test target. Public macOS Actions have generated, compiled and tested the app; 21 simulator tests pass. IPA #31 was installed and launched successfully on a real device according to the owner.

## Phase 0 — Foundation

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| FND-001 | Product and engineering documentation | Done | Design, engine, workflow, limitations, README and task docs committed. |
| FND-002 | Persistent PR named test flight | Done | Open PR from test-flight to main; do not merge without approval. |
| FND-003 | Manual IPA builder | Done | A marked push on test-flight generated and uploaded a verified unsigned IPA artifact. Manual dispatch is configured but its Run button remains unavailable until the workflow exists on the default branch. |
| FND-004 | Test Run workflow | Done | Public Actions Test Run #157 completed repository checks, XcodeGen, scheme discovery, simulator build and all 21 XCTest cases with zero failures. |
| FND-005 | Validate CI YAML and scripts | In Progress | The asset-generation workflow and Python/Swift scripts are added; run Test Run on the updated head to verify YAML, scripts, asset generation and Xcode compilation. |
| FND-006 | Mandatory agent operating contract | Done | Root AGENTS.md defines mandatory context loading, engineering standards, safety, verification, task tracking and handoff. |

## Previous milestone — Device diagnostics and codec validation

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| UI-007 | Redesign Device Information | In Progress | Use the branded About/Licenses visual language, grouped diagnostic cards, adaptive layout and copyable report; pass current-head iOS CI and device review. |
| ENG-013 | Expose additional NOVA output codecs | In Progress | H.264 and HEVC are exposed only when VideoToolbox reports a compatible encoder. UI selection, AVAssetWriter settings, capability validation and independent output codec verification must agree. Add regression tests for codec mapping and unavailable-codec rejection. |
| QA-006 | Validate build 6 | Ready | Run repository validation, XcodeGen, simulator build and XCTest. Then test H.264/HEVC exports, playback, size/quality, cancellation and thermal behaviour on the owner's iPhone. |
| BE-002 | Supabase authentication planning | Backlog | After UI and codec verification, prepare Supabase Auth with Apple, Google OAuth and email; no auth implementation before the owner approves the architecture. |

## Current milestone — Authentication and account stabilization

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| AUTH-001 | Stabilize Supabase iOS authentication | In Progress | Email/password, Google OAuth, Apple sign-in, persisted sessions, callback handling, password recovery and sign-out compile and pass simulator tests. Live provider configuration and device verification remain. |
| AUTH-002 | Verify account/profile API integration | In Progress | Authenticated profile reads/updates, account activity and admin authorization pass backend tests and are verified against a configured Supabase/Vercel deployment. |
| CORE-001 | Re-establish clean iOS build baseline | In Progress | Normal simulator and unsigned IPA workflows build without AI runtime or CocoaPods dependencies; NOVA compression regression tests pass. |
| CORE-002 | Preserve AI implementation for later | Deferred | AI sources, model binaries, checksums, catalogue, licensing code and research scripts remain preserved but are excluded from the current app target. |

## Phase 1 — Project and design

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| IOS-001 | Create native SwiftUI app target | Done | XcodeGen iOS 16 app target generated, simulator-compiled/tested and archived for generic iOS device; unsigned IPA #31 verified; owner reports successful real-device installation and launch. |
| IOS-002 | Establish app architecture | In Progress | Initial App/Core/Features separation and actor-isolated media library exist; review as services expand. |
| UI-001 | Implement design tokens/components | In Progress | Initial semantic colour tokens and reusable card/section components exist; Home/Library media rows and review metadata have VoiceOver grouping/hints. Full Dynamic Type, contrast and VoiceOver audit remains. |
| UI-002 | Adaptive iPhone/iPad shell | In Progress | iPhone dock now follows pushed-navigation depth and hides on About/detail screens; iPad sidebar remains unchanged. Await simulator and device navigation validation. |
| UI-003 | Onboarding/auth screens | Backlog | Sign-in, sign-up, recovery, verification and validation. |
| UI-004 | Home dashboard | In Progress | Home hero, import entry points, quick tools and local recent-media list exist; entitlement-aware cloud card awaits auth. |
| UI-005 | Settings and About | In Progress | Added Toxxic signature, model identifier, installed RAM, total/available storage, live thermal state, copyable device report and New/Fixed/Patched/Removed/Improved/Older patch-note tabs. Await iOS 16 simulator compilation and real-device validation. |
| UI-006 | App icon and brand identity | In Progress | Custom 1024 × 1024 VANTA icon and matching Home header mark are generated into Xcode asset catalogs; Test Run must compile the asset catalog before this is Done. No IPA rebuild solely for routine UI checks. |

## Phase 2 — Backend

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| BE-001 | Supabase schema and migrations | In Progress | Initial migration creates profiles, subscriptions, UTC usage counters, usage events, admin audit records, signup/email triggers, RLS and a restricted admin analytics RPC. Backfill included for existing Auth users. Must be applied and verified against the actual Supabase project before Done. |
| BE-002 | Supabase Auth | In Progress | API validates Supabase access tokens and supports self-service profile updates under RLS. iOS sign-in UI/session persistence, Apple/Google provider dashboard setup, recovery and sign-out integration remain. |
| BE-003 | Resend integration | Ready | Supabase Auth custom SMTP is the selected path for confirmation and recovery email. Provider setup, verified sender domain, templates and production delivery tests require owner credentials and dashboard access. |
| BE-004 | Admin role model | In Progress | Database role defaults to user, clients cannot update role, analytics and audit-read RPCs independently verify admin role, and audit pagination is bounded. Initial admin promotion remains a manual SQL-owner action; audited admin mutations remain. |
| BE-005 | Aggregate analytics | In Progress | Protected SQL RPC returns total/new users, active subscriptions, plan counts and 30-day events. Authenticated activity endpoint records one active event per user per UTC day with a database uniqueness guarantee. Dashboard integration remains. |
| BE-006 | Vercel trusted API foundation | In Progress | Node.js 22 API provides health, verified account/profile GET/PATCH, usage, daily activity and admin analytics/audit routes. Configure Supabase project values in Vercel and verify deployed endpoints before app integration. |

## Phase 3 — Encoding engine

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| ENG-001 | Pin/audit HandBrake source | In Progress | HandBrake 1.11.2 signed tag/checksum and libhb lifecycle API recorded. Source audit confirmed Darwin-only platform source selection, macOS IOKit power calls, macOS availability checks and a broad default contrib graph. Complete retained dependency/licence inventory and iOS feature matrix in the owner-controlled engine repo. |
| ENG-002 | Decide GPL/distribution model | In Progress | Owner agrees to the GPL-compatible HandBrake direction and separate owner-controlled engine source management. Still obtain qualified review of the exact iOS linkage/distribution model, notices and corresponding-source obligations before bundling. |
| ENG-003 | Build libhb for iOS arm64 | Blocked | Requires an owner-controlled engine repository and a patched build driver: upstream 1.11.2 has no iOS target, its Darwin flags assume macOS, and its Darwin module graph includes macOS-only platform sources. Build static arm64 dependencies/libhb with an iPhoneOS SDK, then link and transcode on a physical device. |
| ENG-004 | Swift bridge proof of concept | Blocked | Wait for reproducible iOS arm64 libhb archive and qualified GPL linkage review; then prove scan, encode, cancellation, teardown and AVFoundation output verification in a minimal host app. |
| ENG-005 | Hardware acceleration validation | Backlog | Real-device capability and encode evidence. |
| ENG-006 | Engine abstraction/capability model | In Progress | Shared engine contracts, runtime capability snapshots, configuration validation, progress events and legal job-state transitions are implemented. 24 original contract tests passed in a standalone SwiftPM harness; the new execution-mode contract test and two NOVA capability tests await iOS CI. Full app compilation and a verified adapter remain pending. |
| ENG-007 | Local job lifecycle/recovery | Backlog | Queue, cancellation, output verification and recovery tested. |
| ENG-008 | ANVIL VideoToolbox encoder port | Blocked | For ANVIL only: implement an iOS-specific VideoToolbox backend after the software-only libhb iOS arm64 proof; hardware H.264/HEVC must be runtime-verified and benchmarked on device. NOVA's independent VideoToolbox path is tracked under ENG-011. |
| ENG-009 | iOS background execution/recovery | Backlog | Availability-gated continuous processing on supported iOS versions; foreground and interruption recovery on older versions. |
| ENG-010 | ANVIL HandBrake engine proof | Blocked | Separate owner-controlled engine repository; reproducible iOS arm64 build, physical-device scan/encode/cancel/verify, dependency SBOM and qualified GPL distribution review. |
| ENG-011 | NOVA native engine prototype | In Progress | Added an independent AVAssetReader/AVAssetWriter H.264/AAC MP4 pipeline with runtime VideoToolbox encoder inventory, bounded sample pumping, cancellation, temporary output and independent verification. Await Xcode compilation, simulator tests and physical-device transcode proof. No HandBrake-derived code or ANVIL runtime dependency. |
| ENG-012 | Dual-engine selection and parity | Backlog | Persist user preference, expose only verified capabilities, preserve engine identity per job, reject unsupported requests without silent fallback, and compare both engines on identical fixtures. |

## Phase 4 — Core media features

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| VID-001 | Import and inspect media | In Progress | Media review sheets are keyed to media ID; stale thumbnails are rejected. Photos, in-app Files picker and external Files Open In events route through the shared import model. The Files picker now advertises declared movie UTTypes and acquires its security-scoped URL synchronously in the picker callback before async work begins. External URLs are restricted to supported local video types and copied through security-scoped coordinated 1 MiB streaming with cancellation, staging cleanup and source preservation. Await current-head CI and physical-device verification. |
| VID-002 | Compressor workflow | Backlog | Settings validate, output verifies and saves. |
| VID-003 | Advanced Encoder | Backlog | Controls map to supported capabilities. |
| VID-004 | Preset library | In Progress | Built-in General, WhatsApp Status and YouTube profiles are selectable and persisted for NOVA. Custom preset editing, JSON import/export and physical platform-upload validation remain. |
| VID-005 | Queue | Backlog | Local job state persists and recovers. |
| VID-006 | History | Backlog | Accurate metadata and output comparison. |
| VID-007 | Local library management | Done | Library deletion requires confirmation, accepts only regular files directly inside the app-owned library, rejects external paths and symbolic links, preserves the original source, invalidates the thumbnail and refreshes the visible list. Three deletion regression tests pass in Test Run #156. |

## Phase 5 — Monetisation

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| MON-001 | Approve Free/Pro matrix | Ready | Owner approves exact limits and entitlement source. |
| MON-002 | Review Apple payment policy for Whop | Blocked | Applicable rules and compliant purchase flow documented. |
| MON-003 | Server-verified entitlements | Backlog | Client cannot grant itself Pro. |
| MON-004 | Advertising integration | Backlog | Privacy/consent handled; Pro users ad-free. |
| MON-005 | Premium customisation/presets | Backlog | Premium features use verified entitlement. |

## Phase 6 — Cloud Render

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| CLD-001 | Select storage and retention | Blocked | Provider, limits, lifecycle and deletion approved. |
| CLD-002 | Select persistent worker/queue | Blocked | Provider and worker profile approved. |
| CLD-003 | Signed upload/download | Backlog | User uploads directly to private object storage. |
| CLD-004 | Atomic daily quota ledger | Backlog | One Pro render/day with idempotency and refund rules. |
| CLD-005 | Worker and status updates | Backlog | Retry, timeout, cancel and stale-job recovery tested. |
| CLD-006 | Cloud Render UI | Backlog | Upload, settings, progress, completion and download. |
| CLD-007 | Admin cloud metrics | Backlog | Queue, latency, failure and storage metrics. |

## Phase 7 — AI

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| AI-001 | Model catalogue/licence metadata | Deferred | Existing catalogue, model binaries and licence infrastructure are retained but excluded from the active app milestone. |
| AI-002 | Secure model downloads | Deferred | Revisit after the account and core app milestones are stable. |
| AI-003 | Model compatibility | Deferred | Revisit with a separately validated runtime proof of concept. |
| AI-004 | First AI enhancement | Deferred | Requires a proven native runtime and physical-device verification. |
| AI-005 | Premium model entitlements | Deferred | Retained backend implementation is not exposed in the current iOS app. |

## Phase 8 — Admin and release

| ID | Task | Status | Acceptance criteria |
|---|---|---|---|
| ADM-001 | Admin dashboard | Backlog | Real aggregate analytics and health data. |
| ADM-002 | User/subscription/cloud management | Backlog | Least privilege and audit trail. |
| ADM-003 | Diagnostics/crash reporting | Backlog | Sensitive values redacted and access-controlled. |
| REL-001 | Signing and release automation | Backlog | Signed archive/export and TestFlight process verified. |
| REL-002 | Device/performance testing | Backlog | Minimum OS and representative devices tested. |
| REL-003 | Privacy/security/licence audit | Backlog | Release blockers resolved. |

## Work log

### 2026-12-02 — Engine test scope clarification

- Clarified that the standalone SwiftPM check used copied engine contract/test sources plus a minimal `MediaInspection` fixture. It did not compile the full VANTA app target or link Apple frameworks.
- The repository's Xcode test target automatically includes the new engine source and tests through the existing directory-based XcodeGen source entries, but this has not yet been verified by XcodeGen or xcodebuild.


### 2026-12-02 — HandBrake iOS source audit and app-side contracts

- Inspected HandBrake 1.11.2 `main.defs`, `libhb/module.defs`, `ports.c`, `work.c`, `encvt.c`, `vt_common.c`, `encca_aac.c`, `gcc.defs`, `configure.py` and FFmpeg module configuration.
- Confirmed no first-class iOS build target exists in this tag. Darwin build selection compiles the macOS platform source set and Metal shaders; default Darwin compiler flags use `-mmacosx-version-min`; configure describes sysroot as macOS-only.
- Identified concrete port work: isolate macOS IOPM/CoreServices calls, split Apple encoder registration from macOS platform source selection, replace macOS availability checks with iOS availability, exclude Metal and desktop-only modules, prune the broad contrib graph and select an iOS-compatible AAC path.
- Added `VANTAStudio/Core/Engine/EngineContracts.swift`: immutable encode configuration/request types, engine capability snapshot, codec/software/hardware mapping, bitrate/audio/resolution/FPS validation, progress validation, event types, engine protocol and legal job-state transitions.
- Added 24 engine contract tests covering capability consistency, software/hardware availability, video/audio bitrate limits, source/output dimensions and frame rates, missing audio, progress validity and job-state transitions.
- Verification: copied the contract and its tests into a temporary standalone Swift Package using Swift 6.2.1 in Swift 5 language mode on Linux; `swift test` passed 24 tests with zero failures. This is not an Xcode/iOS build. No xcodebuild, XcodeGen, iOS SDK or physical iOS device is available in this execution environment.
- The separate owner-controlled engine repository is not present in the connected GitHub repository list. Keep GPL-derived engine sources/build scripts out of VANTA until the owner shares that repository. No HandBrake source or binary was added or linked.
- ENG-006 is In Progress. ENG-003/ENG-004 remain Blocked pending the engine repo, iOS port/build and GPL linkage review.


### 2026-12-02 — External-open navigation reset

- Ensured an external Files open event resets the active adaptive NavigationStack before selecting Home and starting import. This prevents an About or other pushed detail screen from remaining above the import destination.
- Applied the reset to both iPhone and iPad navigation stacks. Swift parser accepted the updated root view snapshot; full iOS type-check and UI/device verification remain pending.


### 2026-12-02 — GitHub Actions trigger audit

- Queried the repository Actions run collection for branch `test-flight`. The newest returned Test Run is #236 on an earlier commit and is cancelled; the latest returned IPA workflow is #88 on an earlier non-marker commit and is skipped.
- No workflow run is associated with the current Files/HandBrake source revision. The GitHub contents-API commits are visible on the branch, but no corresponding push workflow was created for them.
- A marker commit was created through the GitHub contents integration, but it did not produce an Actions event. The current task-ledger update restores `[build-ipa]` on the branch head; a user-authenticated push is still required to create a fresh Actions event. Do not treat the older runs as validation of this source revision.



### 2026-12-02 — Verification matrix update

- Updated the limitations register to distinguish the previous 21-test CI revision from the current source, which contains two additional external-file URL tests.
- The latest branch-head commit is marked `[build-ipa]` for a new unsigned archive. GitHub Actions has not returned a run or artifact for commits created through this integration; no build/test success is claimed.

### 2026-12-02 — HandBrake iOS source/API feasibility review

- Confirmed the upstream HandBrake VideoToolbox documentation describes its hardware encoder support for Macs. Apple's VideoToolbox framework exposes VTCompressionSession to iOS, but the existing HandBrake VideoToolbox implementation is under the macOS platform layer. iOS hardware encoding therefore requires a dedicated iOS backend/port; enabling the Mac backend is not a valid approach.
- Mapped the pinned libhb C lifecycle surface from the 1.11.2 header reference: global init, handle creation, scan, title enumeration, job initialization/submission, start/pause/resume/stop, state inspection and cleanup. The API starts internal threads and owns C structures, so Swift integration must be through an opaque C ABI wrapper with serialized ownership and explicit teardown.
- Added a staged build strategy: software-only H.264/AAC MP4 baseline first, then a separate iOS VideoToolbox encoder experiment, followed by codecs/filters/subtitles only when required. Exclude GUI, optical-disc modules, macOS-only platform code, Metal filters and unneeded codecs from the initial device build. A runtime no-hardware flag is not a substitute for excluding unsupported build-time modules.
- Documented iOS job execution, one-active-encode policy, durable job state, output verification, interruption recovery, continuous processing availability gates and the background GPU entitlement boundary.
- No HandBrake source, binary, dependency or bridge was added. The owner-directed separate engine-source repository is not yet available in this session, and the current VANTA branch still has no reproducible iOS arm64 libhb build.
- Evidence reviewed: HandBrake 1.11.2 release and libhb API reference; HandBrake VideoToolbox documentation; Apple VideoToolbox/VTCompressionSession and long-running iOS task documentation.
- Next: after the Files import revision passes CI and its unsigned IPA is available, continue with the owner-controlled engine build repository and create the minimal software-only iOS arm64 build. Do not link libhb into VANTA before the physical-device proof and qualified GPL review.


### 2026-12-02 — Files app external video opening

- Added a supported-video URL validator for local file URLs and the video extensions declared by the app. Non-file URLs and unsupported document types are rejected before import.
- Moved the Home import view model's ownership to the app shell and inject it into Home, so external open events and in-app pickers use the same import state and library refresh path.
- Added root-level `.onOpenURL` handling. Opening a supported video in VANTA resets the adaptive navigation stack, selects Home and passes the security-scoped URL to the existing media-library actor.
- The external-open path reuses the existing NSFileCoordinator read, 1 MiB streaming copy, capacity preflight, progress, cancellation, staging cleanup and byte-count verification. It copies into VANTA storage and does not move or modify the Files source.
- Added the MPEG document UTI declaration and unit coverage for supported extensions, non-video files and remote URLs.
- Verification is pending: this environment has not run XcodeGen, iOS simulator XCTest or a physical-device Files provider flow. A previous baseline marker commit returned no GitHub Actions run or artifact. This commit is marked for a fresh unsigned IPA archive and the Test Run workflow; inspect actual run results before claiming success.
- HandBrake remains unlinked and unbundled. Continue with dependency/build feasibility and licensing gates only after the Files integration passes CI and the current IPA artifact is verified.


### 2026-12-02 — Real-device UI bug fixes and device diagnostics

- Owner-reported defects from physical-device testing: stale thumbnail/metadata when switching clips; custom iPhone dock remains interactive over pushed About screens; Files does not consistently recognise the app as a video destination/importer.
- Isolated review-sheet identity by media ID in Home and Library so each selected clip receives a fresh AVPlayer and MediaReviewViewModel. The review view pauses and releases its AVPlayer item when dismissed. Thumbnail rendering now hides any prior image while the new media ID loads and checks cancellation before publishing results.
- Added a navigation-depth preference from About to the phone root shell. The custom dock animates out while pushed About/detail screens are visible and returns when navigating back. iPad sidebar navigation is unchanged.
- Expanded Files picker filters to movie, MPEG-4, QuickTime and generic video UTTypes. Registered common movie UTIs in CFBundleDocumentTypes and enabled opening documents in place so iOS can associate video files with VANTA. Imported files are still copied into the app library; original source files remain untouched.
- Expanded Device Information with hardware model identifier, installed physical RAM, total and available volume storage, current thermal state, OS/app versions and a copy-to-clipboard report. RAM is explicitly labelled installed memory, not free memory; thermal state refreshes on the system notification.
- Added the Made by Toxxic signature to About the App. Reworked Patch Notes into horizontal category tabs: New, Fixed, Patched, Removed, Improved and Older, with an empty state for releases that do not yet exist.
- Recorded the owner's GPL-compatible HandBrake direction: keep the engine integration source owner-controlled and separate from the HandBrake upstream project; do not expose private repository details in the app UI. A separate repository does not automatically isolate a linked iOS app from GPLv2 obligations, so obtain a qualified review of the exact linkage/distribution model before bundling.
- Verification is pending on a macOS runner. No new IPA was created; only create one after the updated app compiles and passes Test Run, because the owner requested avoiding an IPA per test.
- Next: resolve any CI compiler/configuration failures, then ask the owner to repeat the three real-device flows and confirm the new device report and patch-note navigation.


### 2026-12-02 — Icon pipeline static validation

- Corrected the task ledger and local setup instructions for the new brand asset generator.
- Local temporary-harness checks passed Python syntax compilation, asset catalog manifest validation and the Swift source parser using Swift 6.2.1 on Linux.
- The Swift generator depends on Apple CoreGraphics/ImageIO/UniformTypeIdentifiers and cannot be executed in this Linux environment. The macOS simulator build must execute the generator and compile the asset catalog.
- The connected GitHub workflow actions available in this session do not expose a workflow-dispatch operation, and no new run is associated with the current icon commit. Test Run #157 verifies the previous 21-test app revision, not the new icon pipeline.
- UI-006 and FND-005 remain In Progress until a new macOS Test Run verifies the generated app icon. No IPA has been built for this change.


### 2026-12-02 — VANTA brand identity and HandBrake feasibility baseline

- Added a geometric cyan/blue VANTA mark and generated a matching 1024 × 1024 iOS AppIcon and in-app brand image from a Swift/Core Graphics source. Generated PNGs are build artifacts and are not committed; the source and asset catalog manifests are tracked.
- Configured XcodeGen to compile the AppIcon asset catalog and replaced the Home header's generic waveform symbol with the VANTA mark, wordmark and brand line.
- Updated both macOS build workflows to generate the asset images before XcodeGen. Repository validation checks the source generator, asset catalog manifests and app-icon build setting.
- Owner confirmed the previous IPA installs and launches on a real device. This is recorded as a launch smoke test only; Photos/Files import, metadata inspection, playback and processing remain unverified on device.
- Test Run #157 completed successfully: repository validation, XcodeGen, scheme discovery, simulator build and 21 XCTest cases passed with zero failures. Build IPA #31 remains the current installable artifact; no new IPA was created for this UI change.
- Initial HandBrake 1.11.2 source inspection recorded the official source archive SHA-256 and identified the GPLv2 distribution gate, broad dependency graph, Darwin/macOS-specific source selection and macOS Metal target flags. No HandBrake code or binary was added.
- ENG-001 remains In Progress; ENG-002 remains In Progress pending qualified review of the exact GPL linkage/distribution model; ENG-003 remains Blocked until the owner-controlled engine source is available and a reproducible iOS arm64 build is produced.
- Next: finish icon compilation verification in Test Run, then obtain an explicit GPL-compatible distribution decision before beginning the libhb proof of concept.


### 2026-12-02 — Safe local library deletion

- Added an actor-isolated delete operation that accepts only regular files whose standardized parent directory is exactly the app's imported-media root. It rejects external URLs, nested paths, symbolic links and hidden import staging files.
- Added a destructive confirmation in the Library screen that clearly states the original Photos/Files source is not affected. Added swipe and context-menu entry points plus pull-to-refresh.
- Deleting a library item also invalidates its cached thumbnail and updates the in-memory list only after the file deletion succeeds.
- Added tests for successful deletion with original-source preservation, external-path rejection and symbolic-link rejection.
- Test Run #156 passed after this implementation: 21 XCTest cases, zero failures (9 media inspection and 12 media library). The three new deletion tests verify successful deletion with original preservation, external-path rejection and symlink rejection.
 
### 2026-12-02 — Cancellable, coordinated media import

- Replaced the Files import's single blocking FileManager.copyItem operation with an NSFileCoordinator read and bounded 1 MiB FileHandle streaming copy. The source remains untouched; a hidden staging file is finalized into the library only after the complete byte count is verified.
- Added cooperative cancellation checks between chunks and after synchronization. Cancellation removes the partial staging file and leaves the original source in place.
- Added byte-based import progress and a cancel action to the Home import card. Photos imports also run in a cancellable view-model-owned task; their progress remains indeterminate because the Photos transfer API does not expose reliable byte progress.
- Added a best-effort free-space preflight with a 16 MiB safety margin when the volume reports available capacity, plus a specific insufficient-storage error. Disk-full races remain handled by staging cleanup and source preservation.
- Added regression coverage for cancellation cleanup/source preservation and exact-content copying of a 3 MiB file.
- Public Test Run #153 passed repository validation, XcodeGen generation, scheme discovery, simulator build and 18 XCTest cases (9 media inspection, 9 media library), zero failures. xcodebuild test reported TEST SUCCEEDED.
- Build iOS IPA #28 successfully archived the cancellable import/storage-preflight revision before library deletion. A fresh marked-push archive is required for the current library-management revision.
- Physical-device testing of Files provider coordination, Photos import, large videos, storage exhaustion, cancellation, deletion and thumbnail invalidation remains outstanding.
 
### 2026-12-02 — Bundle version metadata correction

- Inspected the newly generated IPA's Info.plist after the explicit XcodeGen plist change. Launch-screen and orientation metadata are now correctly structured, but `CFBundleShortVersionString` was generated as `1.0` even though project `MARKETING_VERSION` is `0.1.0`.
- Updated XcodeGen `info.properties` to set `CFBundleShortVersionString: "$(MARKETING_VERSION)"` and `CFBundleVersion: "$(CURRENT_PROJECT_VERSION)"`, preserving the central version settings.
- Extended CI's project-spec checks to require both version substitutions. This latest correction must be verified in the next archive's actual Info.plist and build metadata.
 
### 2026-12-02 — Explicit generated Info.plist correction

- Inspected the successful IPA's actual `Payload/VANTAStudio.app/Info.plist`, not just the XcodeGen source. The `INFOPLIST_KEY_UILaunchScreen_Generation` build-setting approach emitted a nested `UILaunchScreen` dictionary instead of the intended top-level launch-screen dictionary. Device-specific orientation arrays were present.
- Replaced the build-setting workaround with XcodeGen's explicit `info.path` and `info.properties` configuration at `build/VANTAStudio-Info.plist`. The app target now disables automatic Info.plist generation while the unit-test target retains its generated plist. The explicit plist declares a top-level `UILaunchScreen: {}`, iPhone portrait/landscape orientations and all four iPad orientations.
- Extended Test Run's repository validation to assert the generated plist path, launch-screen dictionary, orientation arrays and target generation mode.
- The previous Release IPA archive passed and its warnings about missing launch-screen configuration/orientations disappeared, but the plist inspection found the nested dictionary. The explicit Info.plist correction is therefore a separate required fix, not yet verified.
- Next: run the current marker commit through both workflows; inspect the resulting IPA Info.plist and ensure the simulator tests still pass.
 
### 2026-12-02 — First real public iOS build

- Public marked-push Actions execution started both workflows on commit `1ff793282194abf97b494f53c6d3048e1d4aac99`. Repository/workflow validation passed; XcodeGen generation and scheme discovery passed. The first Release archive exposed a compile error: `PhotosPickerItem` was unresolved in `MediaImportViewModel.swift`, which also caused a cascading `HomeView` binding error.
- Added an explicit `SwiftUI` import to `MediaImportViewModel.swift`. The next marked push triggered Test Run #140 and Build iOS IPA #14.
- Build iOS IPA #14 completed successfully on macOS 15 / Xcode 16.4: XcodeGen generation, shared-scheme validation, generic iOS Release archive, app bundle/executable validation, IPA ZIP integrity verification and artifact uploads all passed. Artifact contains `VANTA-STUDIO-unsigned.ipa` and build metadata; SHA-256: `980878f335670a4ab181d9b79a9af273288280e26773c69168a9b524f49858c2`. Artifact is unsigned and not TestFlight-ready.
- Archive warnings revealed that the universal app had no generated launch-screen Info.plist entry and did not declare all interface orientations. Updated `project.yml` with launch-screen generation and device-specific iPhone/iPad orientation settings using documented Xcode Info.plist build settings. Extended CI's project-spec validation to require these settings. The follow-up archive/test run is pending.
- Test Run #140 repository/workflow validation passed, including YAML, embedded Bash, project target/scheme and credential-pattern checks. Simulator XCTest was still in progress when this log was written; no test pass is claimed.
- Files changed in this slice: `MediaImportViewModel.swift`, `project.yml`, `.github/workflows/test-run.yml`, `docs/bugs-and-limitations.md`, `task.md`.
- Next: wait for the fresh CI run to verify the launch/orientation settings, resolve any XCTest or compile failures, then test the IPA on iPhone and iPad. Compression remains blocked on HandBrake feasibility and licensing approval.
 
### 2026-12-02 — Public repository CI and IPA workflow hardening

- Confirmed GitHub repository visibility is `public`; default branch remains `main`.
- Reworked `.github/workflows/manual-ipa.yml` with manual dispatch inputs for project path, shared scheme and Release/Debug configuration, plus a `[build-ipa]` push trigger on `main` and `test-flight`.
- Added safe project-path containment checks, ambiguity rejection when multiple projects/workspaces exist, requested-scheme validation, XcodeGen generation, unsigned device archive, app executable/Info.plist validation, IPA ZIP integrity test, build metadata and SHA-256 output, and artifact/log uploads.
- Removed Bash 4-only `mapfile` usage so the workflow remains compatible with the macOS runner's system Bash 3.2.
- Reworked `.github/workflows/test-run.yml` to validate required files, workflow YAML, embedded Bash syntax, project target/scheme structure and accidental credential patterns, then generate the project and run XCTest on an available iPhone simulator. Test result bundles and Xcode logs are retained as artifacts.
- Updated README and `docs/workflow.md` with public Actions usage, unsigned IPA limitations, manual-dispatch default-branch restriction and the marked-push method for building the unmerged PR branch.
- Updated `docs/bugs-and-limitations.md`; FND-003/004/005 remain In Progress until actual Actions runs complete.
- Verification: GitHub API read-back confirms all changed workflow/documentation files are committed on `test-flight`. The repository is public and PR #1 remains open/unmerged. Workflow run lookup for the new commits returned no runs; the GitHub connector did not expose a workflow-dispatch action. No Xcode archive, simulator test, signed IPA or physical-device result is claimed.
- Next: trigger the marked-push workflow through a user-authenticated GitHub push or use Actions manual dispatch once the workflow exists on `main`; inspect actual logs and fix any compiler/archive failures. Continue physical-device validation after obtaining the IPA.
 
### 2026-12-02 — Media inspection and review

- Added an AVFoundation media inspector that reads positive duration, transformed display dimensions, nominal frame rate, video codec and audio codec/channel/sample-rate details without loading the full video into memory. The filename extension is shown as an extension, not claimed as a parsed container format.
- Added bounded 480×270 JPEG preview generation using AVAssetImageGenerator's asynchronous frame API and a SHA-256-keyed cache in the app Caches directory. Thumbnail generation runs in the media-inspector actor and writes to a temporary file before finalization.
- Added a media review screen with AVPlayer preview, metadata, recoverable inspection errors and a disabled compressor continuation until the local engine is validated.
- Connected Home recent-media rows and the local Library to cached thumbnails and the review screen.
- Added nine media-inspection unit tests for duration formatting/overflow, display resolution/aspect ratio, missing and reported frame rates, audio-track formatting and non-finite audio values. Added two media-library regression tests for empty staged-source preservation and path-safe display filenames.
- Added explicit library-loading states to Home and Library so an asynchronous initial scan is not shown as an empty library.
- Verification: `swiftc -frontend -parse` passed on current snapshots of the media model, inspector and changed test files. A Linux Swift 6.2.1 runtime harness compiled the actual media model/library source (with a stub for Apple's security-scoped URL APIs) and passed checks for source preservation, empty staged-source preservation, path-safe filenames, collision handling and library listing. Eight media-model runtime assertions passed. These checks do not resolve Apple modules or type-check the iOS target, and the stub does not validate iOS security-scoped access. GitHub Actions runs #54, #61 and #62 passed repository/documentation checks and XcodeGen generation, then failed during scheme discovery before `xcodebuild test`. Root cause: the discovery script read only `workspace.schemes`, while `xcodebuild -list -json` for a project returns `project.schemes`. Both Test Run and Manual IPA workflows now handle either JSON shape. Local fixtures passed for both project and workspace shapes. Both current workflow YAML files and every embedded Bash script passed local syntax checks. The workflow correction has not yet been exercised by a new Actions run. Physical-device testing of variable-frame-rate media, audio descriptions, rotation transforms and thumbnail caching remains required.
- Corrected cancellation handling for Photos imports, made the Files picker use the broad movie content type, and renamed the Home section to Recent Media.
- The media library now checks source size before moving staged files, so an empty source is rejected before the move can consume it. Display filenames are reduced to a safe last path component.
- Replaced About placeholder screens with beta 0.1.0 patch notes and an accurate license disclosure for Apple frameworks, unselected third-party dependencies, the HandBrake licensing gate and the unselected project license.
- Added VoiceOver grouping and action hints to Home and Library media rows, hid decorative chevrons/empty-state symbols from accessibility, and labelled review loading states and metadata rows.
- UI-001/UI-005 remain In Progress pending simulator/device layout and accessibility validation.
- Corrected both GitHub Actions scheme-discovery scripts to parse `workspace.schemes` or `project.schemes`; fixture tests cover both Xcode JSON response shapes.
- Added a guarded `[build-ipa]` commit-message trigger for the Manual IPA Builder on `test-flight`, so an unsigned device-test IPA can be produced from the PR branch without merging. Ordinary pushes skip the archive job.
- Added initial Beta 0.1.0 patch notes and a license disclosure page that distinguishes Apple SDK frameworks, absent third-party packages, the unbundled HandBrake candidate and the unselected project license.
- Added VoiceOver grouping/hints for media rows, hid decorative symbols, and labelled review loading and metadata rows. Full Dynamic Type, contrast and VoiceOver validation remains.
- Task VID-001 remains In Progress until macOS CI and physical-device import/review validation are recorded.

### 2026-12-02 — Native app foundation

- Added `project.yml` as the XcodeGen source of truth for an iOS 16 SwiftUI app, iPad support and a shared `VANTAStudio` scheme with a unit-test target.
- Added the initial app source tree: app entry point, semantic theme/components, adaptive iPhone tabs/iPad sidebar, Home, Queue, AI Studio, Settings/About navigation and a functional local Library screen.
- Implemented Photos and Files video import into an app-local Application Support library. Files imports are copied, staged Photos imports are moved into persistent storage to avoid a second full-size copy, and original user media is preserved. Library operations run behind an actor. Imports are staged under hidden temporary names and atomically finalized; abandoned staging files are cleaned on the next library scan. Destination names are collision-safe and retain readable filenames; picker cancellation is not reported as an error.
- Added unit tests for source preservation, unique output names and library listing.
- Updated both GitHub Actions workflows to install XcodeGen and generate the project before Xcode discovery. Excluded the internal project workspace from workspace discovery.
- Added `.gitignore` for generated Xcode project/build artifacts and updated setup, workflow and limitations documentation.
- Verification: GitHub file writes and read-backs completed. Ruby/PyYAML parsed the XcodeGen spec and workflow YAML; embedded bash scripts in both workflows passed `bash -n`. No XcodeGen generation, Xcode/macOS build, simulator, physical-device or GitHub Actions test result is claimed.
- Known blockers: first XcodeGen generation/build/test; physical-device import testing; final bundle identifier confirmation; HandBrake feasibility and GPL distribution decision remain blocked.
- Next: run the Test Run workflow, resolve all compiler/project-spec failures, then implement metadata inspection and a verified media review screen.
 
### 2026-12-02 — Mandatory agent contract

- Added root `AGENTS.md` as the mandatory operating contract for every human and AI agent.
- Defined compulsory context loading, repository inspection, task specification, evidence-based reasoning, incremental implementation, security/privacy rules, media integrity, Swift/SwiftUI standards, engine/licensing gates, AI model handling, backend authorization, testing, Git discipline and task handoff.
- Updated README to identify AGENTS.md as mandatory.
- Verification: file content was committed to the `test-flight` branch; repository read-back and CI execution remain to be checked. No Xcode project exists, so no app build is claimed.

### 2026-12-02 — Documentation and CI foundation

- Inspected repository metadata and initial README.
- Confirmed no Xcode project/workspace or test target at initial inspection.
- Added `docs/design.md`, `docs/engine.md`, `docs/workflow.md`, `docs/bugs-and-limitations.md`, expanded `README.md`, this task board and both GitHub Actions workflows.
- Created the long-lived open PR: [test flight #1](https://github.com/IamAizen17/vanta-studio/pull/1), branch `test-flight` to `main`.
- PR includes the product documentation, task ledger, README and two GitHub Actions workflows; the live PR file list is authoritative.
- GitHub Actions run lookup returned no run for the PR head at the time of inspection; workflow execution remains unverified.
- No Xcode build or simulator test was possible because the repository has no Xcode project/workspace.
- Remaining: validate CI workflows in GitHub Actions, create app target, prove HandBrake iOS feasibility/licensing, choose cloud provider and resolve product decisions.

## Instructions for AI agents

1. Read `AGENTS.md` before every task and re-read it when scope changes.
2. Read this file and the relevant design/engine/workflow/limitations docs.
3. Inspect current repository, branch, working tree and open PR diff before editing.
4. Continue the highest-priority Ready task unless the owner specifies another.
5. Do not start Blocked tasks before resolving blockers.
6. Implement incrementally, test, inspect the complete diff and report exact evidence.
7. Update status, evidence, files, results and follow-ups after every meaningful work session.
8. Update limitations when new issues are discovered.
9. Never merge the persistent PR without explicit owner instruction.

## Task result template

- Task ID:
- Status before/after:
- Summary:
- Files changed:
- Commands/tests:
- Results:
- Verification limits:
- Bugs/risks:
- Commit/PR:
- Next task:

### 2026-12-02 — Owner-requested baseline IPA

- Owner requested a fresh unsigned IPA before continuing the Files-app integration and HandBrake work.
- The initial marked commit `9f05c405295960c56a9db77c5412cf94cadadc1d` returned no push or pull-request workflow runs and no artifact. The owner then explicitly asked to continue work on the issues.
- Implemented the Files external-open path and added regression tests. A subsequent marker commit `661d5bfd6a36253d15e313147e74fb7c08dcd111` also returned no workflow runs or artifact when checked.
- HandBrake research and documentation proceeded without adding or linking engine code. The Files change and current engine feasibility plan remain unverified by Xcode/macOS CI.
- The current task-ledger revision carries the `[build-ipa]` marker. The integration-created commit has not started a workflow; a user-authenticated push is required before the IPA can be built. Inspect the actual Actions run and artifact; do not claim a build unless both are returned and verified.
- The IPA workflow produces an unsigned device IPA, not a TestFlight-signed package.


### 2026-12-02 — Dual-engine direction

- Owner requested two selectable local engines: HandBrake-based ANVIL and independently developed native NOVA.
- Defined a shared app contract, runtime capability gating, explicit engine selection, no silent fallback, independent NOVA implementation, first H.264/AAC scope, identical benchmark fixtures and separate licence inventories.
- ANVIL source/build changes remain outside the VANTA app repository. NOVA may use HandBrake documentation as architectural reference but must not copy its implementation or depend on ANVIL.
- Added ENG-010 through ENG-012. ENG-010 remains blocked pending the separate engine repository; ENG-011 is ready for architecture/prototype work.
- No encoder implementation or physical-device test was performed in this documentation update.


### 2026-12-02 — NOVA native pipeline implementation

- Added `VANTAStudio/Core/Engine/NOVAEngine.swift` as an independently authored native implementation. It discovers available H.264 encoders through VideoToolbox, reads video/audio samples through AVAssetReader, writes MP4 through AVAssetWriter, encodes AAC when requested, preserves source timestamps/orientation, streams samples through readiness-driven queues, limits the engine to one concurrent job, supports cancellation, writes to a unique temporary file and independently verifies the finished streams/dimensions/duration before moving the output to its final destination.
- NOVA currently supports automatic system encoder selection only. Explicit software/hardware selection, frame-rate conversion, HEVC, passthrough audio, subtitles, filters and multi-audio output are not implemented. It must not advertise these as supported.
- Added two NOVA runtime capability tests in `VANTAStudioTests/NOVAEngineTests.swift`. The test target is directory-based in XcodeGen, so no project file edit was required; actual Xcode target inclusion still awaits CI.
- The implementation source has not been compiled against an iOS SDK or run on a simulator/device in this environment. No successful encode is claimed. Validate Swift/API availability, sample ordering, rotated media, audio sync, cancellation races, temporary-file cleanup and output verification on macOS/iPhone before enabling NOVA in the UI.
- ANVIL remains blocked because the separate owner-controlled engine repository is not available through the connected GitHub integration, and this integration does not expose repository creation. No HandBrake source/build scripts were placed in VANTA. Owner must create/share the separate engine repository before ANVIL implementation can begin.
- GPL direction is approved by the owner, but qualified review of the actual combined distribution model and corresponding-source compliance remains a release gate.
- Files changed: `VANTAStudio/Core/Engine/NOVAEngine.swift`, `VANTAStudioTests/NOVAEngineTests.swift`, and this task log.
- Verification: repository read-back only. No xcodebuild, XcodeGen, XCTest, simulator, physical-device encode or benchmark was run for this change.
- Next: obtain a fresh macOS Test Run on this exact branch head, fix compiler/test failures, then run H.264/AAC fixtures on the owner's iPhone. In parallel, owner creates the separate ANVIL engine repository.


### 2026-12-02 — NOVA pipeline hardening

- Enforced NOVA's advertised one-job concurrency limit at actor level, including the asynchronous preparation window. Added cancellation tracking while preparing and kept security-scoped input/output access alive until the operation exits.
- Added a finalization critical section so cancellation cannot race the atomic move from the verified temporary MP4 to the requested destination. Failure/cancellation now emits the matching terminal job-state event.
- Added explicit even-dimension validation and derived AAC sample-rate/channel settings from the source audio format.
- No Apple SDK build or runtime test was available. These changes remain unverified until the macOS workflow and physical-device tests run.


### 2026-12-02 — Shared contract concurrency annotation

- Marked `EncodingValidationIssue` as `Sendable` because NOVA returns typed validation failures across the actor boundary. This keeps the error payload concurrency-safe under Swift concurrency checking.
- Verification remains pending an iOS SDK build; no compiler result is available from this environment.


### 2026-12-02 — Runtime execution-mode capability contract

- Added `supportedExecutionModes` to `EngineCapabilities` and validation for requested execution modes. This prevents the UI from offering software/hardware selection when an engine only supports automatic selection.
- NOVA now reports automatic mode only. Its H.264 software/hardware inventory remains diagnostic capability data, not a promise that users can explicitly select either mode through the current AVAssetWriter pipeline.
- Added a regression test for an unreported execution mode. Current XCTest source count is 50; the new tests have not been run by Xcode.


## NOVA compression workflow checkpoint

- Added a quality-first compression planner with High quality, Balanced and Smaller file profiles. The estimate is derived from source file size, duration, frame rate and selected output dimensions; it is an estimate, not a guaranteed output size or perceptual-quality measurement. High quality is the default.
- Added an iPhone/iPad SwiftUI compression screen connected to NOVA, with original/1080p/720p/480p output sizing, progress, cancellation, actual output size comparison and ShareLink.
- Connected the media review screen to the NOVA compressor. The original source is never overwritten; exports are written to the app's Documents/NOVA Exports directory.
- Added planner unit tests for portrait sizing, no-upscale behaviour, audio-less media and invalid input. NOVA rejects multi-video and multi-audio inputs rather than silently discarding tracks. Added H.264 CABAC and a two-second maximum keyframe interval.
- Verification remains pending: no Xcode/iOS SDK in the current environment. The next macOS Test Run must compile and run the new XCTest cases; physical-device encode tests are still required before NOVA can be called production-ready.


### NOVA CI compile correction

- Test Run #317 completed repository validation successfully but failed the iOS simulator compile on three NOVA issues: explicit CFRelease under ARC, a closure assignment that triggered explicit-self diagnostics, and a malformed preferred-transform load expression.
- Corrected ownership to rely on ARC-managed Core Foundation bridging, assigned the Sendable event handler directly, and simplified the AVAssetTrack preferred-transform load.
- The corrected source is committed on test-flight. A fresh Test Run is still required to confirm the fixes and reveal any subsequent errors.


### NOVA CI compile correction 2

- Test Run #322 passed repository validation and XcodeGen, then found that the encoding operation's initializer did not accept the progress/event handler. The previous assignment therefore resolved to the stored property itself.
- Added the event-handler parameter to the operation initializer and passed the callback from the preparation factory. The latest source is committed; a fresh macOS compile/test run is required.


### NOVA compile failure from Test Run #326

- CI completed XcodeGen and reached Swift compilation. The only reported compile error was in NOVACompressionPlannerTests: the audio-less test called the local `makePlan()` helper without its required `profile` argument.
- Fixed the test helper to default to `.quality`, matching the UI's default profile. Removed a duplicate Combine import from NOVACompressionView.swift.
- Trigger a fresh Test Run and unsigned IPA archive from this commit. No runtime encode or perceptual quality validation has been completed yet.


### 2026-12-02 — NOVA quality, export history and storage management

- Changed Quality First planning to use the source video track's estimated data rate when reported. Removed the aggressive bits-per-pixel ceiling from this profile and stopped arbitrarily capping a measured source audio bitrate. Balanced and Smaller File remain bitrate-reduction profiles. The planner fallback estimates source video bitrate from file size/duration and audio data rate.
- Extended media inspection with source video and audio estimated data rates. Existing model construction remains source-compatible through defaulted optional fields.
- Added persistent local NOVA export history in Application Support. Each completed export records source/output names and sizes, profile, resolution, timestamp, local output path and Photos asset identifier/save error. Deleting the local export keeps the historical record.
- Added automatic Photos save after successful compression using add-only authorization, a retry action on failure, and explicit Photos save status. Added a separate Photos deletion service using read/write authorization and stored local asset identifiers.
- Queue now shows persistent compression history, actual input/output sizes, profile and Photos status, with sharing for existing local exports.
- Added Settings > Storage Management for imported VANTA library files, local exports and Photos assets. Deletion uses confirmation and separates local copies from Photos assets. Imported media deletion reuses the existing path-safe MediaLibrary.deleteImportedMedia operation and clears its cached thumbnail.
- Added Photos permission usage descriptions and history-store tests for persistence, safe deletion and retaining history after local export deletion.
- Verification: source and repository read-back only at this checkpoint. No current-head XcodeGen, XCTest, simulator, IPA archive or physical-device tests have run yet. The Photos permission flows, PhotoKit deletion, AVFoundation bitrate reporting and quality outcomes require macOS CI and device verification.
- Risks: source bitrate matching is not lossless and is not a perceptual quality guarantee. History is local-only. Photos deletion may require full Photos access if the user has limited access and the asset is not accessible.
- Next: run Test Run and unsigned IPA workflows from this commit; fix any compiler/API errors, then test quality and storage lifecycle on the owner's iPhone.


### 2026-12-02 — Beta 0.1.2 queue and export UI

- Reworked Queue into History and Library sections. History retains completed NOVA exports; Library reuses the existing local-media browser. Removed Library from About.
- Added an import-to-review handoff so successful Photos and Files imports present the selected media in Review Media automatically.
- Enabled the Compressor quick tool to start media selection. AI Studio, Advanced Encoder and Presets remain gated because NOVA does not expose their full capabilities.
- Added a dedicated post-compression Export screen with Original/Exported playback selection, timeline scrubbing, actual size comparison, savings/size increase, output metadata, Files document-picker export, native share sheet and Photos save/retry state.
- Added Settings > Report a Bug. Users can include title, reproduction steps, expected/actual behaviour, optional redacted details and device diagnostics, then share the report through the iOS share sheet. No report is uploaded automatically.
- Added a bundled iPhone/iPad model-identifier catalog and a two-column identifier/name reference in Device Information. Unknown identifiers retain their raw identifier and use an unknown-name fallback.
- Added current process memory headroom using Apple's `os_proc_available_memory()`. This is labelled "Available to VANTA", not "free system RAM", and is described as an advisory, changing value.
- Bumped marketing version to 0.1.2 and build number to 2; updated patch notes and corrected a missing comma in the patch-note entry array discovered during inspection.
- Device identifiers were cross-checked against maintained Apple hardware-string catalogs and Apple's iPad identification guide. The catalog is a bundled reference and needs periodic maintenance.
- Verification: source edits only at this point. No current-head XcodeGen, XCTest, simulator, IPA archive or physical-device regression run has been completed. The next marked commit should trigger Test Run and unsigned IPA workflows; inspect both results and artifacts before claiming success.


### 2026-12-02 — Beta 0.1.2 compile fixes

- Fixed the device model catalog array separator that prevented Swift compilation.
- Made the shared AppVersion utility visible to BugReportView.
- Corrected DeviceInformationSnapshot initializer argument order to match the stored-property declaration.
- Triggered the Test Run workflow on this branch update and requested a fresh unsigned device IPA using the guarded [build-ipa] commit marker.
- Verification is pending the new macOS GitHub Actions runs; no successful build, XCTest result or IPA artifact is claimed until those runs complete.


### 2026-12-02 — Platform preset library and upload profiles

- Investigated StatusDrop's public implementation notes and current WhatsApp/YouTube upload guidance.
- Added built-in Quality First, WhatsApp Status HD Short, WhatsApp Status HD Full Length, WhatsApp Status Compatibility, YouTube 1080p SDR and YouTube 720p SDR profiles.
- Added a Presets screen with category filtering, active-profile selection and persisted default selection. The Home Quick Tools Presets entry now opens it.
- Integrated the selected preset into NOVA's bitrate planner and compressor UI. Preset duration limits prevent unsupported WhatsApp clips from starting; long-video splitting is not claimed.
- Added H.264 High profile and network-optimized MP4 output for the upload-oriented workflow.
- Added planner regression tests for WhatsApp bitrate/dimensions, YouTube high-frame-rate bitrate and duration limits.
- Updated design, engine, README and limitations documentation.
- Verification pending: current-head XcodeGen, simulator build and XCTest via GitHub Actions; no local Xcode environment or physical WhatsApp/YouTube upload test is available in this session.
- Changed files: EncodingPreset.swift, PresetsView.swift, NOVACompressionPlanner.swift, NOVAEngine.swift, NOVACompressionView.swift, HomeView.swift, NOVACompressionPlannerTests.swift, README.md, docs/design.md, docs/engine.md, docs/bugs-and-limitations.md, task.md.
- Next: run CI, fix any compile/test failures, then validate representative uploads on a physical iPhone.
- Evidence qualification: StatusDrop's workaround was tested on Android; its iOS behaviour and VANTA's share-sheet approximation remain unverified.

### 2026-12-02 — WhatsApp profile limits refinement

- Inspected StatusDrop's Android client README in addition to its repository overview. Confirmed exact profile envelopes: 1080p CRF 23 up to 29 seconds/15.8 MB, 1080p single clip up to 89 seconds/60 MB, and 720p CRF 24 up to 59 seconds/15.8 MB.
- Updated VANTA's bitrate-targeted approximations to 4 Mbps 1080p and 1.9 Mbps 720p, added duration validation and estimated output-budget warnings.
- Explicitly documented that VANTA does not use x264 CRF, does not automatically split, and does not hard-enforce actual output size. The StatusDrop delivery workaround remains Android-tested only; iOS and VANTA's share-sheet approximation are unverified.
- Added planner assertions for the WhatsApp 1080p size estimate and exact duration limits.
- Verification remains pending on the final commit's GitHub Actions simulator build and XCTest run.

### 2026-12-02 — Beta 0.1.2 build 3 requested updates

- Added YouTube 1440p SDR (16/24 Mbps) and 4K SDR (40/60 Mbps) presets using Google's published upload ranges.
- Restored the previous resolution-aware pixel-rate bitrate ceiling for Standard compression. Explicit YouTube targets bypass the generic ceiling; the source bitrate is never increased.
- Added regression tests for 720p versus 1080p bitrate planning and YouTube 1440p/4K target selection.
- Added a swipe-left delete footnote in Library.
- Reworked patch notes into version/build-specific release tabs, preserving the previous 0.1.2 build 2 and initial 0.1.0 notes.
- Removed available app memory and model identifier references from Device Information. The resolved model name and installed RAM remain visible.
- Added library mutation notifications and foreground refresh so Recent Media updates without restarting the app.
- Photos imports now retain the original asset filename through staging. NOVA exports use [original file name]_vantaoptimized.mp4 and collision-safe suffixes.
- Incremented CURRENT_PROJECT_VERSION from 2 to 3 for this implementation/test milestone.
- Verification pending current-head XcodeGen, simulator build and XCTest. Physical-device encode, Photos import naming and live library behaviour checks remain required.


### 2026-12-02 — Beta 0.1.2 build 5 onboarding and settings milestone

- Added a first-launch-only introduction flow with three pages: welcome/creator credit, what VANTA does, and how local media and user data are handled. Completion is persisted with an app preference; the final action opens the main workspace.
- Added animated Home branding and smoother animated tab selection. Motion respects Reduce Motion for the new animated elements.
- Added Settings > Clear History. It clears local NOVA history records only; it intentionally preserves exported files and any copies already saved to Photos.
- Incremented CURRENT_PROJECT_VERSION to 5.
- Discord community button is pending the owner's actual server invite URL; no invite has been invented.
- Verification: source changes and repository read-back only at this point. Current-head XcodeGen, simulator build, XCTest and physical-device onboarding/transition tests remain pending.
- Next: add the confirmed Discord invite destination, then run CI and finish UI acceptance before beginning Supabase Auth/PostgreSQL integration planning.


### 2026-12-02 — Beta 0.1.2 build 6 Device Information and HEVC milestone

- Redesigned Device Information as a scroll-based set of grouped information cards matching About the App and Licenses, with a shared header hierarchy, surface treatment, border, spacing and key/value rows.
- Updated `docs/design.md` with the Device Information visual language and the runtime-gated codec selection contract.
- Extended NOVA's VideoToolbox inventory mapping to H.264 and HEVC. The compressor offers only codecs reported by the current device, uses codec-specific AVAssetWriter settings, and verifies the completed MP4's actual codec subtype before committing the export.
- Updated compressor and export metadata to show the selected codec; added contract coverage for a reported HEVC encoder and runtime inventory validation.
- Incremented `CURRENT_PROJECT_VERSION` to 6. Google OAuth is confirmed as an additional provider for the later Supabase Auth milestone alongside Sign in with Apple and email; no auth integration is included in this build.
- Verification pending: current-head XcodeGen generation, simulator build and XCTest through GitHub Actions. Physical-device H.264/HEVC encoding, playback compatibility, audio sync, cancellation, memory and thermal checks remain required.
- Next: complete build 6 CI and physical-device codec acceptance. After the UI/codec milestone is accepted, plan Supabase Auth with Apple OAuth, Google OAuth and email, Supabase PostgreSQL/RLS, Resend, entitlement boundaries and account lifecycle before implementing auth.


### 2026-12-03 — Files import hardening and backend foundation

- Expanded the Files importer's advertised UTTypes using the app's declared video extensions, including dynamically generated movie-conforming types for AVI, MKV and MPEG variants.
- Acquired the Files provider's security-scoped resource synchronously in the SwiftUI picker completion callback and kept it active for the complete asynchronous import. The media library now accepts an explicit indication that the caller already owns the scope, avoiding reliance on acquiring it only after an actor hop.
- Added a separate `backend/` Vercel project foundation using Node.js 20 and no runtime dependencies. Added a public liveness endpoint and a protected `/api/v1/me` endpoint that validates bearer tokens with Supabase Auth. Client metadata is not treated as authorization data; private credentials remain Vercel environment variables.
- Added Node built-in tests for bearer parsing, missing configuration, successful Supabase user validation, invalid sessions and upstream failure.
- Verification pending: current-head GitHub Actions iOS build/XCTest, backend Node tests and a physical-device Files provider import test. Supabase and Vercel environment configuration have not been supplied, so deployed authentication is not yet active.


### 2026-12-03 — Backend foundation expansion

- Added Supabase migration/configuration for profiles, subscriptions, daily usage, usage events and admin audit logs. Added RLS, signup provisioning, existing-user backfill, email synchronization and server-only admin analytics RPC.
- Added protected account/profile and usage endpoints plus an admin overview endpoint. Admin authorization is enforced inside PostgreSQL and service-role credentials remain server-side.
- Added Supabase REST helpers and tests for caller-token forwarding, service-role isolation, RPC requests and auth validation.
- Added Vercel environment and deployment documentation, Supabase CLI migration instructions, initial admin bootstrap procedure, Apple/Google provider setup guidance and Resend SMTP setup guidance.
- Extended GitHub Actions to run Node 22 syntax checks and backend tests alongside the existing iOS checks.
- Not marked complete: no Supabase project credentials or Vercel deployment access were provided. iOS auth integration and R2 signed-download code have since been implemented; applying migrations, configuring OAuth providers and SMTP, setting R2 credentials, payment integration and any cloud/AI workers remain pending.


### 2026-12-03 — Backend implementation PR #2

- Added authenticated profile PATCH support. Only display name and HTTPS avatar URL are accepted; the caller's Supabase access token and RLS govern the database update. Role, plan, email and entitlement fields are not writable through this route.
- Added strict profile payload validation with regression tests for privilege-field rejection, Unicode-aware name length, malformed URLs and unsafe avatar schemes.
- Added a daily active-user endpoint. It derives the user ID from the verified session and records at most one event per UTC day through a service-role-only SQL function and partial unique index.
- Added a paginated admin audit read endpoint. The SQL function independently checks the actor's database admin role and clamps page size/offset.
- Added migration `202612030002_account_activity.sql` and extended CI to check both migration files, backend route syntax and the test suite.
- External setup remains intentionally separate: no production Supabase credentials, Vercel deployment, OAuth provider secrets, Resend SMTP or R2 bucket credentials are present in this repository. Payment and worker providers have not been selected.



### 2026-12-03 — Supabase authentication and private AI model downloads

- Added the Supabase Swift client to the iOS target with Keychain-backed session persistence, native Sign in with Apple, Google OAuth, email/password sign-in and signup, email confirmation redirects, password recovery and sign-out.
- Added the Account screen and Settings account entry. AI Studio now requires an authenticated session; local import, NOVA compression, export and library workflows remain available without login.
- Added an iOS model catalogue/download manager. It requests an authenticated download authorization from Vercel, downloads the ONNX binary directly from private Cloudflare R2, validates the expected file metadata, byte size and SHA-256 checksum, then installs the verified file in Application Support.
- Added the initial private model catalogue for `Glide-x2-half.v1.onnx` (frame interpolation, FP16, 2x) and `Compact-general-x4.fp32.onnx` (upscaling, FP32, 4x). Both remain unavailable until the owner uploads the binaries and publishes their exact size and SHA-256 metadata.
- Added migration `202612030003_ai_models.sql` for the catalogue, download audit and server-only entitlement RPC, plus migration `202612030004_model_integrity.sql` to prevent enabling models without size/checksum metadata.
- Added five-minute R2 SigV4 signed download URLs. Model authorization and Pro checks are performed by PostgreSQL; service-role and R2 credentials remain server-only.
- Added the `vanta://auth-callback` redirect and XcodeGen build settings for the Supabase URL, publishable key and Vercel API base URL.
- Cloud rendering, payment processing and on-device ONNX inference are not part of this implementation. Downloading a model does not enable AI processing until the inference pipeline is separately implemented and validated.
- External setup remains pending: Supabase project/provider configuration, Vercel deployment and environment variables, private R2 bucket credentials, and the two ONNX binaries. Current-head iOS simulator CI is pending; do not treat the implementation as deployment-ready until CI and live provider configuration are verified.


### 2026-12-03 — AI scope deferred; authentication and core app stabilization

- Owner approved pausing AI features so the current milestone can focus on Supabase Auth, account data and core compression stability.
- Removed the AI Studio tab and Home quick-tool entry. Updated account and subscription screens so they no longer describe model downloads or AI entitlements as active product functionality.
- Excluded AI inference, model-library and licence-store Swift sources from the active XcodeGen app target. Excluded AI runtime tests from the active test target. Original sources, model archives, checksums, backend catalogue/licensing code and research scripts are retained for later work.
- Removed the ONNX Runtime CocoaPods dependency and Objective-C bridging header from the normal app build. The standard simulator and IPA workflows now use the generated Xcode project and resolve the existing Supabase Swift package directly.
- Disabled the AI model-to-IPA workflow job. Model archive inspection remains a separate archival workflow.
- Updated AI runtime documentation and task status to make the deferral explicit.
- Verification: GitHub Actions repository/backend validation and iOS Simulator build/test workflow are triggered by the current branch update. No result is claimed until the new run completes. Live Supabase configuration, OAuth provider setup and physical-device authentication/compression tests remain outstanding.


### 2026-12-03 — Beta 0.1.3 UI, encoder and recovery work

- Updated the app display name to Vanta Studio and advanced the marketing version/build to 0.1.3 (7).
- Added a reusable animated brand mark, shared motion tokens, title-case onboarding branding and corrected privacy/backend explanations.
- Refined navigation and preset transitions, including the bottom dock's removal animation and Reduce Motion handling.
- Changed the seven-tap version gesture into a reversible Developer Tools show/hide toggle.
- Added advanced video bitrate and AAC audio controls with recalculated output estimates.
- Added a persistent local encoding recovery journal, a worker actor, iOS background execution leases and Queue retry-from-start controls.
- Selected FFmpegKitNext v9.0.2 as Engine A and added a manual iOS XCFramework build workflow. Engine A is not yet linked into the app; NOVA remains Engine B and the active encoder.
- CI and physical-device verification remain pending on this branch. Do not mark these tasks Done until current-head checks and iPhone testing pass.
