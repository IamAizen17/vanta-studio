# VANTA STUDIO Engine Architecture

**Status:** Proposed architecture; iOS build feasibility not yet verified.

## 1. Goals

Provide reliable local transcoding, advanced settings constrained by real capabilities, low peak memory, cancellation/recovery, clear local/cloud separation and a modular engine boundary. Do not claim features until a real device test proves them.

## 2. Intended technology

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
