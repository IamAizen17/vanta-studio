# VANTA STUDIO Engine Architecture

**Status:** FFmpegKitNext is selected as Engine A; native package integration and physical-device validation remain in progress. NOVA is Engine B and remains the active local implementation.

## 1. Engine responsibilities

### Engine A: FFmpegKitNext 9.0.2

FFmpegKitNext is the native FFmpeg integration selected for broad local transcoding. The pinned upstream source is `arthenica/ffmpeg-kit-next`, tag `v9.0.2`. Its iOS frameworks are built from source with the upstream Nix-based iOS build script. The repository workflow `.github/workflows/build-ffmpeg-engine.yml` builds XCFrameworks and a local Swift Package manifest as a CI artifact.

The Objective-C bridge in `VANTAStudio/FFmpegBridge.h` and `VANTAStudio/FFmpegBridge.m` isolates FFmpegKit's session API from Swift. `FFmpegEngine` implements the shared `EncodingEngine` contract. The bridge is compiled in a runtime-unavailable mode when the generated FFmpegKitNext headers are not linked.

The native package is not yet part of the normal XcodeGen app target. Engine A must remain unavailable in the UI until the generated local package is inspected, linked, and validated. The generated package folder must remain intact because its manifest references the XCFrameworks by relative path. Do not commit generated framework binaries or use an unverified archive.

### Engine B: NOVA

NOVA is VANTA's independently implemented AVFoundation/VideoToolbox pipeline. It uses AVAssetReader and AVAssetWriter, queries VideoToolbox encoder availability at runtime, writes to a temporary MP4, supports cancellation and verifies the output before finalization.

NOVA remains available while FFmpeg Engine A is being integrated. The user explicitly chooses the engine. A failed FFmpeg job must not silently restart through NOVA, and a failed NOVA job must not silently switch to FFmpeg.

## 2. Shared engine contract

Both engines implement `EncodingEngine` and consume an immutable `EncodingRequest`. The shared capability snapshot describes:

- Supported containers and video codecs.
- Hardware and software codec availability.
- Supported execution modes.
- Supported audio modes.
- Runtime limits and maximum concurrent jobs.

The selected engine validates the complete configuration before processing. SwiftUI must not expose a codec, bitrate, audio mode, frame rate or resolution unless the selected engine reports support for that request. Engine-specific SDK objects and command arguments remain behind the adapter boundary.

Each job retains its engine identifier in the recovery journal. Recovery retries the same engine; it must not substitute another implementation. The local worker allows one active encode and serializes lifecycle changes.

## 3. FFmpegKitNext integration contract

The official iOS API uses the `ffmpegkit` module and the `FFmpegKit` Objective-C class. The generated local Swift Package product is `ffmpeg-kit`. The app bridge uses argument-array execution rather than shell command strings so file paths and filter arguments containing spaces remain individual arguments.

The bridge must provide:

- Runtime availability and encoder inventory.
- Asynchronous execution and per-job session identity.
- Per-session progress and completion.
- Cancellation that also handles the race where cancellation arrives before the native session identifier is registered.
- Cleanup of session bookkeeping after completion.
- No global process launch, command-line executable or shell interpolation.

The engine must validate file URLs, preserve the source, reject an existing final destination, write to a unique temporary output, independently inspect the finished MP4 and atomically move it into the final destination only after verification.

## 4. Native package build and integration

Run the **Build FFmpeg Engine A** workflow manually from `ui-encoder-013`. It checks out the pinned tag and runs:

```sh
./nix-ios.sh -p xcode26 -x --spm --disable-arch-arm64e
```

The workflow uploads the generated package and XCFrameworks as an artifact. Before app integration:

1. Inspect the generated `Package.swift` and confirm the `ffmpeg-kit` product and `ffmpegkit` module.
2. Inspect each XCFramework's `Info.plist` and confirm the required iOS device and simulator slices.
3. Confirm the package's relative framework paths resolve and all linker dependencies are present.
4. Link the local package to the app target without committing generated binaries.
5. Generate the Xcode project, build the simulator target and run all XCTest cases.
6. Build for iOS arm64 and install on a physical iPhone/iPad.
7. Verify runtime encoder inventory, H.264/AAC output, HEVC only when reported, progress, cancellation, output integrity, source preservation, memory and thermal behaviour.

A successful framework build alone does not prove app linkage or a working device transcode.

## 5. Licensing and distribution

The default FFmpegKitNext iOS build is LGPL-3.0. Keep GPL and non-free libraries disabled unless the owner explicitly approves a different distribution model. Review the exact generated package, enabled FFmpeg components, direct and transitive dependency licences, required notices, source/relinking obligations and codec patent exposure before distribution. This document is an engineering record, not legal advice.

## 6. Current verification limits

- The Swift adapter and Objective-C bridge are present.
- The manual XCFramework workflow is present.
- The generated frameworks have not yet been successfully built, inspected and linked into the app target.
- The current recorded Test Run #907 passed repository/backend validation; its iOS Simulator build/test job was cancelled. No current-head iOS compile or XCTest success is claimed.
- No physical-device FFmpeg transcode, cancellation test, output comparison or performance benchmark has been completed.

## 7. Acceptance criteria

Engine A is ready for normal user selection only when the generated package is linked, CI builds and tests the app with the package present, and a physical device completes representative H.264/AAC jobs with independent output verification. Cancellation, recovery, source preservation, output collisions, audio integrity, supported codec selection, memory and thermal behaviour must also pass. Until then, keep the runtime unavailable state truthful and keep NOVA available as the explicitly selected alternative.
