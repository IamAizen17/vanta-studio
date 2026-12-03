# FFmpeg Engine A

## Selected implementation

Vanta Studio uses FFmpegKitNext v9.0.2 as its native FFmpeg integration. The upstream project provides source and build scripts, not ready-made iOS binaries. The repository pins the source tag and generates the iOS XCFrameworks and local Swift Package manifest during GitHub Actions.

## Build configuration

The dedicated workflow runs on GitHub's `macos-26` arm64 image and verifies that Xcode 26 or newer is selected before starting the upstream build. Nix compilation is limited to four build cores to constrain resource use on the hosted runner. It:
- builds against the iOS 16.0 deployment target
- includes arm64 device and arm64 simulator slices
- enables the iOS VideoToolbox integration
- keeps GPL and non-free libraries disabled
- generates the local Swift Package product ffmpeg-kit
- checks the package manifest and XCFramework slice metadata

The pinned upstream build command is:

    ./nix-ios.sh -p xcode26 -x --spm --target=16.0 --enable-lib-ios-videotoolbox --disable-arch-arm64e --disable-arch-arm64-mac-catalyst --disable-arch-x86-64 --disable-arch-x86-64-mac-catalyst

The generated Package.swift references sibling XCFramework directories. Keep the package directory and every referenced framework together. The Objective-C module is ffmpegkit.

## App integration and validation

The workflow generates a temporary XcodeGen specification that adds the generated local package to the VANTAStudio app target. It then:
1. Resolves the local FFmpeg package and existing app dependencies.
2. Runs the iOS Simulator XCTest suite with the native bridge linked.
3. Archives a generic iOS device build with the same package.
4. Packages and uploads an unsigned IPA and the native XCFramework artifact.

The regular XcodeGen target remains buildable without generated native binaries. FFmpeg is unavailable in builds where the package is not linked. The UI must use the runtime capability probe and must not infer codec availability from a build setting or device model.

## Runtime adapter

FFmpegEngine implements the shared EncodingEngine contract. FFmpegBridge.m owns the Objective-C API boundary and provides asynchronous argument-array execution, encoder inventory probing, session-scoped cancellation and per-session progress callbacks.

The adapter validates local input/output URLs, supported codecs and execution modes, bitrate ranges, source track counts and frame-rate constraints. Hardware codec availability requires both a compiled FFmpeg VideoToolbox encoder and a matching hardware-accelerated entry in VideoToolbox's encoder inventory. It writes to a unique temporary MP4 and verifies the video codec, requested dimensions, requested frame rate, audio mode, duration and non-zero output size before moving the result to its final path.

Commands are passed as argument arrays rather than shell strings. HEVC output uses the hvc1 MP4 sample-entry tag. AAC and audio passthrough are separate modes; passthrough is accepted only when the output retains the source audio codec.

## Supported initial scope

- MP4 container
- H.264 and HEVC when the runtime reports a compatible encoder
- VideoToolbox hardware encoding when exposed by the build and device
- Software H.264/HEVC only if the runtime reports those encoders
- AAC audio when the runtime reports the encoder
- Compatible audio passthrough
- Resolution scaling and frame-rate reduction
- One video track and at most one audio track
- One active encode per engine instance

The initial build deliberately does not enable GPL codec libraries. Do not claim x264/x265 support unless the runtime inventory actually reports those encoders. There is no silent fallback to NOVA.

## Licensing and distribution

FFmpegKitNext is LGPL-3.0 by default. Enabling GPL-licensed libraries changes the resulting binaries to GPL-3.0. The current build configuration omits the GPL option and enables no GPL or non-free external libraries.

Before App Store distribution, review the exact generated dependency inventory, notices, corresponding-source and relinking obligations, and codec patent obligations with qualified counsel. This document is an engineering record, not legal advice.

## Validation status

The Swift adapter and Objective-C bridge are present. The dedicated workflow is responsible for building the native artifacts, linking the temporary app project, running simulator tests and producing an unsigned device IPA. Physical-device encoding, cancellation, playback, memory and thermal validation remain required before Engine A is considered production-ready.
