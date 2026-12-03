# VANTA STUDIO Engine Architecture

**Status:** Proposed architecture; iOS build feasibility not yet verified.

## Current beta engine map (2026-12-03)

- **Engine A: FFmpegKitNext.** Selected native FFmpeg integration. The source is pinned to upstream tag `v9.0.2`. A manual GitHub Actions workflow builds iOS XCFrameworks and a local Swift Package manifest using the upstream Nix-based iOS build script. Native app linkage and on-device encode validation are still pending.
- **Engine B: NOVA.** The active local implementation uses AVFoundation, AVAssetReader/AVAssetWriter and VideoToolbox. It remains the working engine while Engine A is built and validated.
- The app must not silently fall back between engines. A selected engine must expose runtime capabilities and validate the complete request before processing.
- HandBrake/libhb research below is retained as historical feasibility work. It is not the selected Engine A implementation and must not be added to the active iOS target.

## 1. Goals

Provide reliable local transcoding, advanced settings constrained by real capabilities, low peak memory, cancellation/recovery, clear local/cloud separation and a modular engine boundary. Do not claim features until a real device test proves them.

## 2. Intended technology

### 2.1 HandBrake feasibility baseline (2026-12-02)

The current upstream stable release selected for investigation is **HandBrake 1.11.2**. The official source archive is `HandBrake-1.11.2-source.tar.bz2`, SHA-256 `12b046350f2422dc28783ff94229aff4ba5fe5e683431e057355d36163b2593a` (verified against the HandBrake project's published checksum list). The signed release tag resolves to commit `9eb6c936803e8b071035b1a77662cb0db58441ea` (verified signature). This is a candidate source pin, not an approved dependency or bundled binary.

Source inspection covered the release's `configure`, `make/configure.py`, `make/include/main.defs`, `make/include/metal.defs`, `libhb/module.defs`, `LICENSE` and `COPYING`:

- The upstream product is officially distributed for Linux, macOS and Windows; no official iOS build target or iOS binary is documented.
- The make configuration builds `libhb`, but its Darwin path compiles `libhb/platform/macosx` sources and Metal shaders. The inspected Metal compile flags include `-std=macos-metal2.4`. The source does not expose a ready-made iOS target in the inspected build definitions.
- `libhb/module.defs` declares a substantial dependency surface including FFmpeg, x264, x265, libvpx, SVT-AV1, dav1d, zimg, subtitle/font libraries, DVD/Blu-ray libraries and others. The final build can be reduced through feature selection, but each retained dependency needs an exact version, licence and iOS build audit.
- The pinned FFmpeg module is version 8.0.2 with SHA-256 `2a8b8840c0bc78f5ed1576f98eba7df00c05f87fd6d07fad16efcd9333016edf`; its upstream HandBrake build flags include `--enable-gpl`. Other inspected contrib pins include x264 snapshot `20250729-3222`, x265 snapshot `20260216-13309`, SVT-AV1 4.1.0, dav1d 1.5.3, zimg snapshot `20250624` and libass 0.17.4. Their exact archive hashes are recorded in the corresponding upstream `contrib/*/module.defs` files; this is not yet a complete licence inventory.
- The HandBrake `LICENSE` states that a compiled HandBrake build is GPLv2. The Fraunhofer FDK AAC library is explicitly incompatible with GPLv2 and is excluded by default; it must not be enabled in a distributable build.

**Owner distribution direction (2026-12-02):** The owner accepts a GPL-compatible release path for the HandBrake/libhb component and intends to keep VANTA application code out of the HandBrake upstream project. The engine integration/build sources are to be maintained separately under owner control and shared by the owner when ready. Do not submit VANTA app sources, credentials, product assets or unrelated code to the HandBrake project. Do not add engine-repository names, URLs, source locations or private implementation details to the app UI, About screen, patch notes or public product metadata.

This direction does not by itself settle whether a proprietary iOS app that links to or embeds libhb can be distributed without releasing the app-side bridge or other combined-work source under GPLv2. A separate repository is a source-management boundary, not necessarily a copyright/licensing boundary. Before bundling or linking, obtain a qualified GPL review of the exact linkage and distribution model, the complete corresponding-source obligations, modifications, build scripts and dependency notices. Until then, keep the engine isolated behind a narrow adapter interface and do not link GPL binaries into the app.

**Conclusion:** libhb is a plausible source-level candidate, but iOS arm64 compatibility is unproven. A macOS build or simulator compile is not evidence of an iOS device build. The Darwin platform layer, Metal target, POSIX/threading assumptions, dependency set, VideoToolbox integration and iOS sandbox/file access need a minimal arm64 proof of concept. Do not add HandBrake source, binaries or a bridge to the app until the owner approves a GPL-compatible distribution strategy.

Evidence: [HandBrake 1.11.2 release](https://github.com/HandBrake/HandBrake/releases), [official source checksums](https://github.com/HandBrake/HandBrake/wiki/Checksums), [HandBrake licence](https://github.com/HandBrake/HandBrake/blob/1.11.2/LICENSE), [source build definitions](https://github.com/HandBrake/HandBrake/tree/1.11.2/make).

## 2.2 iOS feasibility findings and implementation strategy

The current HandBrake documentation describes its VideoToolbox hardware encoders as supported on Macs, not iPhones or iPads. This is an important boundary: Apple's VideoToolbox framework itself is available to iOS apps, but that does not make HandBrake's existing macOS VideoToolbox backend portable to iOS. HandBrake's documented VideoToolbox implementation and the `libhb/platform/macosx` sources must be treated as macOS-specific until an iOS build proves otherwise.

Apple exposes `VTCompressionSession` for application-controlled video compression. An iOS implementation can therefore be technically possible through a dedicated iOS encoder adapter, but that would be a port/new backend, not simply enabling HandBrake's Mac encoder. Hardware availability, supported codecs, profiles, dimensions, rate-control properties and bit depth must be discovered at runtime. The app must not infer hardware support from device model alone.

The pinned libhb C API exposes a viable control surface: process initialization (`hb_global_init` / `hb_global_init_no_hardware`), handle creation (`hb_init`), asynchronous source scanning (`hb_scan`), title enumeration (`hb_get_titles`), job creation (`hb_job_init_by_index`), job submission (`hb_add`), start/pause/resume/stop (`hb_start`, `hb_pause`, `hb_resume`, `hb_stop`), state inspection (`hb_get_state` / `hb_get_state2`) and handle cleanup (`hb_close`, `hb_global_close`). These are C APIs with HandBrake-owned structures and threads. Swift must not directly manage those structures or assume calls are safe from arbitrary concurrent queues.

### Required staged build

1. **Source and dependency inventory:** pin every source archive and commit; verify checksums/signatures; generate a complete SPDX/CycloneDX-style inventory with direct/transitive licences, configure flags and enabled codecs/filters. Exclude FDK AAC. Do not use unpinned package-manager resolution in release builds.
2. **Minimal iOS arm64 static build:** use the Xcode iPhoneOS SDK and Apple Clang with an explicit iOS deployment target. Start with the smallest software-only feature set that can scan a normal MP4 and produce H.264/AAC MP4. Exclude DVD/Blu-ray, GUI, updater, macOS-only platform code, Metal filters, Core Audio macOS modules and optional codecs not required by the first proof. A no-hardware runtime flag does not remove macOS-only source files or link dependencies at compile time.
3. **Native sample proof:** link the static libraries into a minimal iOS host app through a narrow C ABI. Scan one bundled test clip, create a job, encode to a unique temporary output, independently inspect the output with AVFoundation, and compare duration, streams and decode integrity.
4. **Cancellation and ownership:** prove that cancellation stops scan/encode work, all libhb threads terminate, callbacks cannot outlive their owner, all C allocations/handles are released, and partial output is removed. Test cancellation during scan, encode and finalization.
5. **Hardware encoder experiment:** only after the software-only path passes, implement or adapt an iOS-specific VideoToolbox encoder work object. Verify hardware use from VideoToolbox-reported properties, not from a requested flag. Test H.264 first, then HEVC only when the device reports support. Compare quality at matched bitrate, speed, peak memory, energy and thermal impact against software x264.
6. **Feature expansion:** add codecs, audio formats, subtitles, filters, HDR and higher bit depths one at a time, each with a build flag, licence record, compatibility test and output-validation fixture. Do not include every upstream module by default.
7. **Release integration:** produce deterministic device archives, record library versions/build flags/SBOM and notices, validate arm64 linkage and App Store packaging, and publish the exact corresponding source required by the approved GPL distribution model.

### Initial codec scope

The first acceptance target should be deliberately narrow: MP4 input, H.264 video output, AAC audio output, source audio passthrough where valid, one active encode, no AI filters, no hardware-acceleration promise and no subtitle conversion. This validates the demux/decode/filter/sync/encode/mux lifecycle before adding expensive modules. Hardware H.264 and HEVC are separate later gates. AV1, x265, SVT-AV1, VP9, optical-disc readers, broad subtitle/font stacks and GPU filters should remain disabled until there is a concrete product requirement and device/build evidence.

### iOS job execution

The engine must run outside the main actor and expose only normalized, immutable events to SwiftUI. Start with one active local encode. Persist job identity, source reference, temporary output path, configuration version, engine version and last durable state. A process termination must reconcile the queue and remove or quarantine partial outputs; it must never report an interrupted job as completed.

For newer iOS versions, evaluate `BGContinuedProcessingTask` for user-initiated exports that should continue after the app backgrounds. Apple documents this as a foreground-started continuous task suitable for video export, with system-visible progress and cancellation. GPU use in the background requires the Background GPU Access entitlement and runtime support. The app targets iOS 16, so this must be availability-gated; older systems need a foreground-first policy, a short UIKit background assertion for cleanup, and interruption/recovery rather than a promise of uninterrupted background encoding. Force-quitting the app still cancels continuous processing.

### Proof gates before app integration

- Reproducible iOS arm64 dependency build from pinned source.
- Link and launch on a physical iPhone/iPad, not only Simulator.
- Real H.264/AAC transcode with independent AVFoundation verification.
- No source modification, no output collision, no leaked temporary files.
- Cancellation during active work with clean thread/resource shutdown.
- Peak resident memory, CPU, elapsed time, energy and thermal measurements.
- Background/foreground and force-quit recovery behaviour.
- Complete dependency licence inventory and qualified review of GPL linkage/corresponding-source obligations.

**Current decision:** keep the VANTA app independent of libhb until the minimal iOS build and distribution review pass. Do not add a speculative Swift bridge, fake encoder capabilities or a fallback that silently changes quality/codec settings.

Evidence: [HandBrake VideoToolbox documentation](https://handbrake.fr/docs/en/latest/technical/video-videotoolbox.html), [HandBrake 1.11.2 libhb API reference](https://fossies.org/dox/HandBrake-1.11.2-source/handbrake_8h.html), [Apple VideoToolbox](https://developer.apple.com/documentation/VideoToolbox), [Apple VTCompressionSession](https://developer.apple.com/documentation/VideoToolbox/VTCompressionSession), [Apple long-running iOS tasks](https://developer.apple.com/documentation/backgroundtasks/performing-long-running-tasks-on-ios-and-ipados).

## 2.3 HandBrake 1.11.2 iOS port findings

This section records direct source inspection of the pinned 1.11.2 tag. These are source-level findings, not a successful iOS build.

### Confirmed build-system gaps

- `make/include/main.defs` selects the `macosx` platform module for Darwin/Xcode builds. `libhb/module.defs` adds every `libhb/platform/macosx/*.c`, `*.m` and `shaders/*.metal` source to libhb whenever `HOST.system=darwin`. There is no `platform/ios` source directory or iOS-specific platform selection in this tag.
- `make/include/gcc.defs` generates `-mmacosx-version-min` for Darwin. The configure option help describes `--sysroot` as macOS-only, and the deployment-target option is associated with Xcode builds. There is no first-class iPhoneOS SDK/deployment-target setting. A valid iOS build therefore needs a controlled build-system patch or an external build driver that injects the iOS target triple, iPhoneOS SDK sysroot and deployment target into every C, C++ and dependency compile/link invocation.
- The Darwin module graph is broader than the first product target. `make/include/main.defs` adds dav1d, SVT-AV1, zimg, FFmpeg and DVD/Blu-ray libraries, while the Darwin branch adds additional libraries including x264, subtitle/font libraries and audio/video dependencies. `libhb/module.defs` declares a large transitive dependency list. The initial iOS build must explicitly prune unsupported/unneeded modules and compile-time feature references, rather than build the desktop dependency set and hope the linker discards it.
- The Darwin FFmpeg configuration enables VideoToolbox hardware decode paths, but its configured encoder list is explicitly curated after `--disable-encoders`. The HandBrake VideoToolbox encoder is a separate libhb work object in `libhb/platform/macosx/encvt.c`, not an assumption that FFmpeg's VideoToolbox decoder flags provide an encoder.
- The Darwin default disables HandBrake's FFmpeg AAC selection. The existing Apple AAC work object is in `libhb/platform/macosx/encca_aac.c` and imports AudioToolbox and CoreAudio headers. The first iOS proof must deliberately choose an iOS-SDK-compatible AAC path. The candidate is FFmpeg's native AAC encoder, enabled explicitly in HandBrake configuration, subject to successful arm64 link and output validation.
- `libhb/ports.c` includes CoreServices and `IOKit/pwr_mgt/IOPMLib.h` under the broad `__APPLE__` macro and calls IOPM power-assertion functions. That is a macOS power-management implementation, not an iOS app background-execution policy. Isolate it behind an OS-specific platform interface. iOS must not link against macOS IOPM or pretend a desktop sleep assertion guarantees background encoding.
- `libhb/work.c` selects the VideoToolbox encoder for Apple builds and includes `platform/macosx/vt_common.h` under `__APPLE__`. The current work-object registration and source selection are coupled to the macOS platform directory and need a clean Apple-platform abstraction or an iOS-specific implementation.
- `libhb/platform/macosx/vt_common.c` contains macOS-specific availability checks for encoder quality and multipass behaviour. An iOS port must use iOS API availability and query the actual encoder/property dictionaries at the requested dimensions. It must not copy macOS version assumptions to iOS.

### First build configuration

The first build should be a **static, software-only libhb** with no GUI, CLI, Metal shaders, optical-disc support, background power assertion, x265, AV1, VP9, subtitle/font stack or unused filters. Keep only the demux/decode, scale/format, H.264 software encoder, AAC audio encoder, MP4 muxer and required synchronization/timing code. Keep FDK AAC disabled. Keep one active encode.

The macOS build runner must use Xcode's iPhoneOS SDK and Apple Clang with a target equivalent to `arm64-apple-ios16.0`. All contrib libraries must receive the same target triple, sysroot, deployment target and static-link policy. Host-built tools may run on the macOS runner, but no host architecture library may leak into the iOS archive. Record Xcode, SDK, Clang, Python, CMake/Autotools and source revisions in the build manifest.

Do not publish a build command as reproducible until it has run from a clean checkout twice and the resulting archive's architecture, platform load commands, linked symbols and dependency closure have been inspected. The current upstream configure defaults are not a valid iOS build recipe.

### Build and runtime proof sequence

1. Patch the build graph for an explicit `iphoneos-arm64` target and a deliberately small module/feature matrix.
2. Build every retained dependency as an arm64 iOS static library from pinned source and verified checksums. Generate a machine-readable dependency/licence inventory.
3. Build libhb static with no desktop platform modules or Metal assets. Confirm exported symbols and unresolved references.
4. Link a minimal iOS host app against the static archive and required Apple frameworks. Launch on a physical device.
5. Scan a known MP4, submit one H.264/AAC job, write to a unique temporary destination, then inspect the completed file independently with AVFoundation. Check video/audio tracks, codec, dimensions, duration, timestamps and decodability.
6. Cancel during scan, encode and finalization. Confirm worker threads stop, callbacks are drained, C handles are closed, temporary outputs are removed and source bytes remain unchanged.
7. Measure wall time, peak resident memory, CPU, output size, energy and thermal state on the owner's iPhone 11 before attempting hardware encoder work.

### NOVA output codec support

The current NOVA adapter has a device-discovered H.264/HEVC output path. `NOVAEncoderInventory` reads VideoToolbox's encoder list and advertises only H.264 or HEVC codecs for which the system reports an available software or hardware encoder. The compression UI builds its codec picker from that runtime capability snapshot. The adapter maps the selected codec to the corresponding AVFoundation writer codec, checks `canApply(outputSettings:forMediaType:)`, and independently verifies the output format description subtype before finalizing the file.

This is a two-codec implementation, not a general promise of every codec supported by other platforms. AV1, VP9, ProRes and additional containers are not advertised by NOVA. They require separate verified encoder/container paths, compatibility checks and physical-device validation. H.264 remains the compatibility default when available; HEVC is offered only when discovered.

### App-side engine contract implemented

VANTA now has a platform-independent contract layer in `VANTAStudio/Core/Engine/EngineContracts.swift`. It defines MP4 output, H.264/HEVC identifiers, AAC/passthrough/no-audio modes, software/hardware/automatic execution selection, immutable requests, engine capability snapshots, typed validation issues, progress events and legal job-state transitions.

Capability validation requires every advertised video codec to map to at least one real software or hardware implementation. It rejects unsupported codecs, unavailable execution modes, invalid bitrates, audio settings that do not match the selected audio mode, missing source audio, odd/too-small YUV420 output dimensions, output sizes/FPS above reported engine limits and malformed capability snapshots. The contract intentionally contains no default capability snapshot and no fake engine implementation. No compression UI may advertise a capability until a concrete adapter reports it.

The contract and its 24 focused tests passed in a standalone Swift Package harness using Swift 6.2.1 in Swift 5 language mode on Linux. The harness used the copied contract/test sources and a minimal MediaInspection fixture; it did not compile the full VANTA app target. This is a domain-logic check only. The tests have not yet run in Xcode or on iOS, and the protocol is not connected to a working encoder.

### Current blocker and ownership boundary

The connected GitHub account does not currently expose the separate owner-controlled engine repository described in the distribution direction. Keep the HandBrake port/build driver and any GPL-derived source changes in that owner-controlled engine repository. Do not copy upstream HandBrake source into the VANTA app repository. VANTA may keep the neutral app-side contract, but do not link or bundle libhb until the separate source repository is available, the iOS arm64 proof passes, and the exact GPL linkage/corresponding-source model receives qualified review.

Evidence inspected: [HandBrake 1.11.2 main module selection](https://github.com/HandBrake/HandBrake/blob/1.11.2/make/include/main.defs), [libhb platform source selection](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/module.defs), [Darwin compiler flags](https://github.com/HandBrake/HandBrake/blob/1.11.2/make/include/gcc.defs), [configure options](https://github.com/HandBrake/HandBrake/blob/1.11.2/make/configure.py), [Apple platform power calls](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/ports.c), [libhb work-object routing](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/work.c), [VideoToolbox encoder](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/platform/macosx/encvt.c), [VideoToolbox availability](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/platform/macosx/vt_common.c), [Apple AAC encoder](https://github.com/HandBrake/HandBrake/blob/1.11.2/libhb/platform/macosx/encca_aac.c), [FFmpeg module configuration](https://github.com/HandBrake/HandBrake/blob/1.11.2/contrib/ffmpeg/module.defs).

## 2.4 Intended technology

### HandBrake

HandBrake is the intended transcoding foundation. The candidate is its transcoding library (libhb), not its desktop GUI and not an assumption that the desktop CLI can simply be embedded in iOS.

Before integration, pin an upstream tag/commit and establish iOS build support, toolchain, required libraries and licences, available codecs/muxers/filters/hardware paths, linking model, ABI, resource ownership, cancellation, callbacks, background recovery and App Store implications. Do not claim iOS support until a reproducible arm64 device build and actual transcode succeed.

### Apple frameworks

Use AVFoundation for media integration, VideoToolbox for hardware codec capabilities and native encode/decode paths when deliberately integrated, CoreMedia for timing/sample representation and CoreVideo for pixel buffers. Core ML/Metal/Core Video are candidates for future AI inference. Avoid unnecessary decode/re-encode stages or two competing encoders for one job.

### FFmpeg

FFmpeg is not selected as primary engine. Evaluate it only if a specific required feature is missing or impractical in the HandBrake/Apple stack. Adoption requires technical evidence, licence review, binary-size review and explicit task update.

## 3. Layered architecture

1. SwiftUI presentation.
2. Application use cases: InspectMedia, ValidateConfiguration, CreateJob, StartJob, CancelJob, ExportResult.
3. Domain types: media metadata, immutable encode configuration, capability snapshot, job state and result.
4. Engine abstraction protocol.
5. HandBrake adapter and native bridge.
6. Apple media adapter where appropriate.
7. Persistence for jobs, presets and recovery.
8. Cloud service client for upload/submission/status/download. It is not a local engine.

The UI must never call libhb directly.

## 4. Engine interfaces

Define Swift-facing contracts equivalent to:
- MediaInspecting: inspect source and return metadata/capabilities.
- EncodingEngine: validate, start, emit events, cancel and clean up.
- EncodingEngineFactory: select an engine using validated capability snapshot.
- JobRepository: persist lifecycle and recovery state.
- OutputManaging: allocate unique temporary output, verify it and export safely.

A request includes input reference, output destination, container, codecs, resolution/FPS policy, quality/bitrate mode, audio/subtitle/metadata policy, filters, engine preference and job identifier.

A result includes output URL, actual size/duration/streams, engine/version, warnings and completion time. Do not mark a job complete until output exists, is non-empty and can be independently inspected.

## 5. Capability discovery

Discover actual support for containers, video/audio codecs, passthrough, hardware acceleration, dimensions/FPS limits, pixel formats/profiles, filters, subtitle handling and decoders. Validate every configuration before start. Unsupported settings are disabled with explanation; never silently change user choices.

Hardware encoding is not automatically higher quality or lower power. Do not promise AV1, 4K or 120 FPS on every device.

## 6. Media inspection

Use system Photos picker and correct security-scoped access for Files. Inspect metadata without loading the entire source into memory: duration/timebase, container, video dimensions/codec/profile/FPS/pixel format, audio streams/channel layout, subtitles and relevant metadata. Distinguish nominal and variable frame rate.

## 7. Memory and thermal behaviour

- Stream media incrementally; never load full video into RAM.
- Bound frame/packet queues.
- Start with one active local encode.
- Monitor memory pressure and thermal state.
- Release native resources deterministically.
- Keep engine work off the main actor.
- Benchmark real devices before claiming throughput/battery performance.

## 8. Job lifecycle

Normal: `created -> validating -> preparing -> running -> finalizing -> completed`.

Other states: `waiting`, `cancelling`, `cancelled`, `failed`, `interrupted`, `needsAttention`.

Persist state and recovery metadata. On relaunch reconcile persisted state, temporary files and engine status. Partial output must never appear completed.

Cancellation signals the engine, waits for native work to stop, releases resources, removes incomplete output unless retention was requested and persists cancelled state. Retry uses a new attempt ID and never overwrites a valid result.

## 9. Output lifecycle

1. Allocate unique app-controlled temporary path.
2. Check available storage where practical.
3. Run engine.
4. Finalize container.
5. Verify output size and readability.
6. Move/copy to destination with safe file coordination.
7. Persist final metadata.
8. Clean temporary files.

Never overwrite source media. Confirm replacement of an existing destination.

## 10. Local versus cloud processing

Local: source stays on device, engine runs locally, export uses Photos/Files permissions, no upload required.

Cloud: disclose upload and retention; obtain short-lived signed upload URL; upload to private object storage; submit idempotent job; worker processes and stores output; client observes authenticated status; download using short-lived signed URL; expire objects under defined policy.

Long encoding jobs must not execute inside Supabase Edge Functions. Backend functions authorize, reserve quota, issue URLs and create jobs. Persistent workers perform encoding.

## 11. Proposed cloud components

- Supabase Auth for identity.
- Supabase DB for jobs, entitlements and quota ledger.
- Edge Functions or secured backend for authorization, atomic quota reservation and signed URLs.
- Cloudflare R2 is a candidate, not a confirmed storage choice.
- Render or VPS persistent worker is undecided.
- Durable queue with retry/dead-letter handling.

Workers require isolated job directories, resource/time limits, input validation, safe argument handling, strict configuration allowlists, idempotent claim/completion, heartbeat/stale-job recovery, redacted logs and guaranteed cleanup.

One daily Pro render is enforced server-side. Reserve atomically after valid acceptance. Define refund rules for upload failure, user cancellation and server failure. Use idempotency keys to prevent duplicate quota consumption.

## 12. AI model pipeline

Future direction: Core ML for supported models, Metal for custom compute and Core Video for frame integration. Catalogue metadata includes version, checksum, licence, file size and device requirements. Downloads must resume, verify SHA-256, check storage/compatibility and support safe update/removal. Treat model files as untrusted data; never load unverified artifacts.

## 13. Licensing and distribution gate

HandBrake is GPL-2.0. Bundling or adapting its code can impose source availability and other obligations; dependencies may have additional licences. Before adding code/binaries:
1. Pin exact source.
2. Inventory dependency licences.
3. Decide distribution and source model.
4. Document notices/source obligations.
5. Review App Store distribution implications.
6. Obtain legal advice if proprietary distribution is intended.

A wrapper, private repository, static library or separate process does not automatically remove copyleft obligations. Do not integrate until the owner approves the licensing direction.

## 14. Proof-of-concept tests

Required gates: reproducibly build HandBrake core/dependencies for iOS arm64; link into minimal Swift app; inspect a sample; encode MP4/H.264; test another supported combination; cancel an active encode; independently verify output; measure memory/thermal behaviour on physical device; test interruption/recovery; audit binary size and licence notices.

Unit tests: configuration validation, capability mapping, job state transitions, quota/idempotency, output verification and preset schema.

Integration tests: real sample media, corrupt/unsupported input, no-space, cancellation/retry, app termination and cloud upload/job/result.

## 15. Open technical unknowns

libhb build compatibility for iOS 16+, codec/filter support, VideoToolbox integration, worker provider/hardware, storage/retention, AI model/device matrix and licensing/distribution model.

## 16. Dual-engine architecture: ANVIL and NOVA

VANTA will ship two independently selectable local encoding engines. Both implement the existing neutral `EncodingEngine` contract. The app must not assume that either engine is available until its adapter reports verified runtime capabilities.

### Engine identities

- **ANVIL** is the internal code name for the HandBrake 1.11.2/libhb-based engine. Its source, build driver, dependency pins, patches, SBOM and GPL notices remain in a separate owner-controlled engine repository. Do not copy libhb or GPL-derived implementation code into this app repository.
- **NOVA** is the internal code name for VANTA's independently developed native iOS engine. It is not a HandBrake fork and must not link to libhb, FFmpeg, x264 or other ANVIL implementation libraries. It may learn architectural concepts from HandBrake's public documentation and observed behaviour, but all NOVA implementation code must be independently authored against Apple APIs and separately licensed dependencies.

These are internal code names. The user-facing selector should display **HandBrake Engine** and **VANTA Engine**. The selected engine must be visible in the job details and export history. An optional **Automatic** choice may select only among engines that explicitly report support for the requested configuration; it must never silently switch engines after a job starts.

### Shared application boundary

The existing `EncodingEngine` protocol and request/capability/state types are the common boundary. Each engine gets its own adapter and lifecycle owner. The UI sends one immutable validated request and receives normalized progress, state, warnings and a final output-verification result. Engine-specific settings must be represented as typed, versioned options rather than leaking libhb or VideoToolbox structures into SwiftUI.

Capability reporting is runtime-derived and engine-specific. A codec appearing in the shared enum does not mean both engines support it. Presets must be resolved against the selected engine's capabilities before the job is accepted. If the user explicitly chooses an engine that cannot satisfy the request, reject the job with a useful validation error. Do not silently degrade codec, resolution, FPS, audio or quality settings.

### NOVA implementation direction

NOVA should begin as a focused native pipeline using system frameworks, not as an attempt to recreate every HandBrake feature at once:

1. **Inspect:** use AVFoundation asset/track metadata to identify duration, video/audio tracks, dimensions, nominal and variable frame rate, transform, colour properties and audio layout.
2. **Read/decode:** use AVAssetReader and track outputs with native pixel formats where possible. Bound all sample and frame queues; never load the whole source into memory.
3. **Transform:** implement resize, crop, orientation and colour-preserving pixel conversion as explicit pipeline stages. Use Core Image/Metal only where measurement shows a benefit and where supported-device behaviour is verified.
4. **Encode:** use VideoToolbox compression sessions for direct encoder control and runtime capability discovery. Start with H.264, then HEVC only when the device reports the required profile/property support. Distinguish hardware and software execution accurately.
5. **Audio:** read source audio through AVFoundation and encode AAC using a supported Apple media path. Passthrough is permitted only when container, codec and stream constraints are proven compatible; otherwise transcode or reject according to the selected configuration.
6. **Mux/finalize:** use AVAssetWriter for MP4 output, interleaving audio/video samples and preserving timestamps, orientation and supported metadata. Finalize exactly once and treat writer failure as job failure.
7. **Verify:** reopen the output independently with AVFoundation and verify tracks, codecs, dimensions, duration, timestamps and readability before reporting completion.

Apple documents AVAssetWriter as supporting MP4 writing, sample re-encoding and interleaving concurrent tracks. AVAssetReader track outputs expose source samples and recommend native decoder pixel formats to avoid unnecessary conversion. These APIs provide a realistic native starting point, but do not guarantee that every codec/profile/container combination is available on every iPhone. See [AVAssetWriter](https://developer.apple.com/documentation/avfoundation/avassetwriter), [AVAssetReader](https://developer.apple.com/documentation/avfoundation/avassetreader) and [VideoToolbox](https://developer.apple.com/documentation/videotoolbox).

### First NOVA acceptance scope

The first NOVA milestone is intentionally narrow: local MP4 input, H.264 MP4 output, AAC audio, scaling, frame-rate preservation, progress, cancellation and independent output verification on a physical iPhone. Establish correctness and resource bounds before adding HEVC, passthrough, HDR, subtitles, advanced filters, custom rate control or AI processing. Unsupported input must fail clearly without modifying the source.

### Fair engine comparison

ANVIL and NOVA must run the same deterministic media fixture set and equivalent output configurations. Compare output validity, visual quality at matched bitrate, audio integrity, file size, elapsed time, peak memory, CPU, energy and thermal impact. Record device model, iOS version, engine build, codec/profile, dimensions, FPS, bitrate and settings. Do not claim one engine is faster or higher quality from different settings or a single sample. Each engine can remain useful for different workloads.

### Licensing and source separation

HandBrake's compiled build is GPLv2 and its dependency licences must be inventoried. A separate repository does not remove obligations that may apply to a combined distributed app. Keep ANVIL isolated until the exact linkage/distribution model and corresponding-source obligations are reviewed by qualified counsel. NOVA must have its own dependency and licence inventory. Do not copy HandBrake source, implementation code or GPL-derived patches into NOVA merely because public guides were used as references.

### Delivery sequence

1. Complete ANVIL's source/build proof in the separate engine repository.
2. Build NOVA's minimal AVFoundation/VideoToolbox prototype independently in that same engine workspace or a separately approved native-engine repository, with no ANVIL code dependency.
3. Prove both engines against the shared contract and identical test fixtures.
4. Add a persisted engine preference and a per-job engine identity only after at least one real adapter is operational.
5. Expose only capabilities proven on the current device and OS. Keep the second engine unavailable in the UI until its physical-device proof passes.

**Current status:** shared contracts exist and the initial NOVA AVAssetReader/AVAssetWriter implementation is now in source, but it has not yet been compiled or device-verified. ANVIL remains blocked pending the separate engine repository. Neither engine is enabled for user-facing compression until its physical-device proof passes.


## 17. NOVA implementation checkpoint

The first independent NOVA pipeline source is now in `VANTAStudio/Core/Engine/NOVAEngine.swift`. It uses AVAssetReader track outputs for video and PCM audio, AVAssetWriter for H.264/AAC MP4 output, and VideoToolbox's encoder inventory for runtime H.264 capability mapping. Sample buffers are pumped only when each writer input is ready, with separate serial queues and one active job. It preserves source sample timestamps and the source preferred transform, rejects unsupported frame-rate conversion and explicit software/hardware selection, writes to a unique partial MP4, verifies the completed file through AVFoundation, and only then moves it to the requested destination. The original source is never modified.

The current code is an initial implementation, not a validated engine. It has not been compiled against the iOS 16 SDK, run in the simulator, or tested on physical hardware. In particular, confirm the imported VideoToolbox encoder-list dictionary bridging, AVAssetWriter orientation/dimension behaviour, audio/video timestamp synchronisation, writer cancellation semantics, output verification on rotated and variable-frame-rate media, and memory/thermal behaviour. Keep NOVA hidden from the user-facing engine selector until these checks pass.

NOVA currently supports H.264 and HEVC MP4 output when VideoToolbox reports a compatible system encoder, optional AAC audio, automatic system encoder selection and source frame-rate preservation. The app filters codec choices using the runtime encoder inventory and independently verifies the selected codec in the completed output. It does not support explicit software/hardware selection, frame-rate conversion, audio passthrough, multiple audio tracks, subtitles, filters, HDR guarantees or custom rate-control modes. HEVC remains subject to physical-device encoding, playback and thermal validation.

Two runtime inventory tests were added in `VANTAStudioTests/NOVAEngineTests.swift`. They have not yet been executed by Xcode. The existing standalone Linux SwiftPM contract harness does not compile this AVFoundation/VideoToolbox implementation.

ANVIL implementation remains blocked until the owner supplies a separate engine repository. The connected GitHub integration currently has no repository-creation action. Keep all HandBrake source, derived patches, build scripts and dependency source out of this app repository.


## 17. NOVA compression workflow checkpoint

NOVA now has a first end-to-end app workflow on the working branch. The media review screen opens a dedicated SwiftUI compressor. Users can select High quality, Balanced or Smaller file, retain the original resolution or downscale to 1080p/720p/480p, inspect an estimated output size, start/cancel encoding and share the completed MP4.

The planner derives a conservative target bitrate from the imported file's average bitrate (file bytes and duration), the selected profile, output pixel count and nominal frame rate. The high-quality profile is the default and targets 92% of the estimated source video bitrate, subject to a resolution/frame-rate ceiling. Audio is re-encoded to AAC at a capped bitrate. This is bitrate targeting, not a perceptual quality guarantee or a CRF-equivalent rate-control mode. Actual output size and visual quality depend on the source, motion, codec, encoder implementation and device.

NOVA currently supports a single H.264 or HEVC video track when the matching VideoToolbox encoder is reported, at most one AAC audio track, MP4 output, automatic system encoder selection and source frame-rate preservation. It does not preserve subtitles, multiple audio/video tracks, HDR metadata or all source metadata. It does not provide passthrough, frame-rate conversion, explicit software/hardware selection or custom encoder tuning. Multi-track video/audio inputs are rejected rather than silently dropping extra tracks.

The app writes output into its Documents/NOVA Exports directory and never overwrites the source. If the actual output is not smaller, the UI reports that fact rather than claiming a successful size reduction.

**Verification gate:** planner XCTest cases are added, but the new source has not yet been compiled or tested by Xcode. A successful macOS Test Run is required, followed by real-device tests using high/low bitrate, portrait/landscape, variable-frame-rate, audio/no-audio, multi-track, HDR, long-duration and cancellation samples. Compare actual file size and inspect visual/audio quality at matched playback conditions before enabling this as a stable feature.


## NOVA quality-first bitrate policy

Quality First uses the source video's reported estimated data rate as the target average video bitrate when available. If the track does not report a valid rate, NOVA estimates a fallback from source file size and duration, subtracting the source audio estimate where available. Quality First does not apply the low bits-per-pixel ceiling used by the smaller-file profiles, and it does not cap a measured source audio bitrate at an arbitrary AAC ceiling. This intentionally allows an output that is similar in size or larger when the source is already efficient.

Balanced and Smaller File may reduce bitrate and apply resolution/frame-rate-based ceilings. All profiles re-encode to H.264/AAC, so none is mathematically lossless. Source bitrate matching is a conservative target, not a perceptual quality guarantee: codec efficiency, encoder implementation, rate-control behaviour, source noise, motion, HDR/bit depth and metadata can change the result. A future quality study must compare representative source/output pairs using objective metrics and human visual inspection on real devices.

## 2.4 Platform upload presets (2026-12-02)

The initial built-in preset catalogue follows current public platform guidance:

- WhatsApp's iPhone Help Center documents that HD media is not available for Status, Status videos are limited to 90 seconds, and the default video limit/resolution may vary with connection speed (100 MB/720p on faster connections; 64 MB/480p on slower connections). These are platform-side limits and can change.
- StatusDrop's public README describes three tested Android workflows: 1080p clips up to about 29 seconds/16 MB, 1080p single clips up to 90 seconds (reported around 45 MB), and 720p clips split into longer parts. Its quality-preservation sequence is chat delivery, download/save, Gallery resend with HD enabled, then forward the newly sent copy to My Status. The project labels this as small manual testing and says WhatsApp does not document the behaviour.
- VANTA's initial iOS profiles adapt bitrate/dimension targets but do not reproduce StatusDrop's automatic splitting or delivery backend. NOVA preserves source frame rate; StatusDrop reports converting 60 FPS sources to 30 FPS. Do not claim the two encoders are identical.
- YouTube's published SDR upload recommendations are H.264 in MP4, 4:2:0, High Profile, CABAC, frame reordering, closed GOP, source frame-rate preservation, and 8/12 Mbps at 1080p or 5/7.5 Mbps at 720p for standard/high frame rates. NOVA configures H.264 High, CABAC, frame reordering, a 2-second keyframe interval and network-optimized output. AVAssetWriter does not currently expose all YouTube muxing/bitstream controls used in the recommendation, so this is an upload-oriented preset rather than a conformance claim.

Primary references:
- WhatsApp Help Center: https://faq.whatsapp.com/453914586839706/?cms_platform=iphone&locale=en_US
- StatusDrop: https://github.com/Shamanthnp1/WAstatus
- YouTube upload encoding: https://support.google.com/youtube/answer/1722171

- StatusDrop's mobile client README specifies a 15,800,000-byte accepted clip size (60,000,000 bytes for the no-splitting 1080p mode), 1080×1920 H.264 x264 CRF 23 up to 29 seconds, 1080p no-splitting up to 89 seconds, and 720×1280 x264 CRF 24 up to 59 seconds. The Android client splits clips and validates exact output bytes before delivery.
- VANTA's AVAssetWriter implementation is bitrate-targeted, not x264 CRF. It approximates those duration/size envelopes with 4 Mbps 1080p and 1.9 Mbps 720p targets, enforces source-duration limits, and warns when estimated size exceeds the selected profile's target. Actual output bytes are measured after encoding, but the current preset flow does not re-encode or reject an output that exceeds its estimate.
- The StatusDrop quality-preservation sequence is based on its Android client and its own small manual test set. Its delivery path uses WhatsApp delivery infrastructure; VANTA has no equivalent bot/delivery service. VANTA's iOS share-sheet approximation is unverified.

## 2.5 YouTube 1440p and 4K SDR profiles

- Added 1440p SDR targets: 16 Mbps at 24/25/30 FPS and 24 Mbps at 48/50/60 FPS.
- Added 2160p SDR targets: 40 Mbps at standard frame rates and 60 Mbps at high frame rates. These sit within YouTube's published ranges of 35–45 Mbps and 53–68 Mbps.
- The source bitrate is never increased to meet a platform recommendation. The planner caps the measured source video bitrate at the selected platform target.
- Output dimensions never upscale. A 1440p or 4K profile selected for a smaller source retains the smaller source dimensions.
- AVAssetWriter support is checked when the writer is prepared. High-resolution profiles do not guarantee every device/codec/thermal condition can encode that resolution.

Source: https://support.google.com/youtube/answer/1722171



## 2026-12-02 — NOVA HEVC capability extension

NOVA now maps VideoToolbox encoder-list entries for H.264 and HEVC into the shared capability snapshot. The compressor displays only codecs reported by that runtime inventory, prefers H.264 as the initial selection when available, and lets the user select HEVC when present. AVAssetWriter receives codec-specific settings: H.264 High/CABAC properties remain H.264-only, while HEVC uses its own codec identifier and common bitrate/keyframe properties. The completed MP4 is reopened and its video format subtype is checked against the requested codec before the output is committed. This is an implementation milestone, not physical-device proof. Validate real HEVC encodes, output playback in Photos/Files and common receiving apps, dimensions/orientation, audio synchronisation, cancellation, file integrity, memory and thermal behaviour on supported iPhones and iPads.
