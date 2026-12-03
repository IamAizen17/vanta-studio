# FFmpeg Engine A

## Selected implementation

Vanta Studio uses FFmpegKitNext as the native FFmpeg integration layer for Engine A. The upstream FFmpegKit project is retired; FFmpegKitNext is its official source-only continuation. It provides an iOS build script, Objective-C wrapper API and local Swift Package manifest generation.

Pinned source: `arthenica/ffmpeg-kit-next` tag `v9.0.2`.

The native iOS frameworks are not distributed as ready-made binaries by FFmpegKitNext. They must be built for the iOS device and simulator SDKs, then integrated as XCFrameworks. The repository workflow `.github/workflows/build-ffmpeg-engine.yml` performs this build manually and uploads the generated frameworks and local Swift package as a CI artifact.

## Current app state

- Engine A: FFmpeg, native framework build and app linkage pending.
- Engine B: NOVA, active AVFoundation and VideoToolbox implementation.
- The compression UI identifies both engines and does not expose FFmpeg as selectable until its native runtime is linked and validated.
- The active app target does not download or execute an FFmpeg command-line binary.
- No GPL or non-free external libraries are enabled in the build command.

## Build

Run the **Build FFmpeg Engine A** workflow manually from the `ui-encoder-013` branch. It checks out the pinned upstream tag and runs:

```sh
./nix-ios.sh -p xcode26 -x --spm --disable-arch-arm64e
```

The output is under `ffmpeg-kit-next/prebuilt/`. The workflow verifies the generated `Package.swift`, expected `ffmpeg-kit` product, XCFramework metadata, iOS device arm64 slice and iOS Simulator slice before uploading the artifact.

The generated Swift package must be inspected before adding it to `project.yml`. Its `ffmpeg-kit` product, `ffmpegkit` module, framework dependencies, device/simulator slices and linker settings must be verified against the generated manifest. Do not copy generated framework binaries into the app source tree or commit unverified archives.

## Encoder requirements

The intended initial feature set is local MP4 output with H.264 or HEVC video and AAC audio. Prefer FFmpeg's Apple VideoToolbox encoders where the built configuration exposes them. Runtime capabilities must be queried and validated; a codec must not appear in the UI merely because the FFmpeg build was configured with a corresponding encoder name.

The integration must provide:

- asynchronous command execution and cancellation
- per-session progress and error reporting
- input/output path validation
- temporary output and atomic finalization
- independent output verification
- no silent fallback to NOVA when an FFmpeg request fails
- capability-based advanced encoder controls

## Licensing and distribution

FFmpegKitNext is LGPL-3.0 by default. Enabling GPL libraries changes the resulting bundle to GPL-3.0. The build must remain on the default LGPL configuration unless the product owner explicitly approves a GPL distribution model. Non-free libraries must not be enabled.

Before App Store distribution, review the exact generated dependency inventory, license notices, corresponding-source and relinking obligations, and any codec patent obligations with qualified counsel. This document is an engineering plan, not legal advice.

References:

- https://github.com/arthenica/ffmpeg-kit-next
- https://github.com/arthenica/ffmpeg-kit-next/blob/v9.0.2/apple/README.md
- https://ffmpeg.org/platform.html
