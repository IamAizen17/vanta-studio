

### 2026-12-03 — FFmpeg engine continuation and engine cleanup

- Confirmed FFmpegKitNext 9.0.2 as Engine A and NOVA as Engine B. Removed the obsolete HandBrake/ANVIL architecture and licensing direction from the active agent contract, engine architecture, README, limitations register and task board.
- Hardened the FFmpeg bridge against cancellation arriving before the native session identifier is registered. Added per-job bridge cleanup so completed/cancelled sessions do not leave stale session bookkeeping.
- Strengthened FFmpeg output verification to check the requested video codec, audio-track expectation, AAC codec when selected, requested dimensions, duration and non-empty output before finalization.
- Confirmed the official FFmpegKitNext iOS API uses the `ffmpegkit` module, `FFmpegKit` Objective-C API and generated local Swift Package product `ffmpeg-kit`.
- Test Run #907 repository/backend validation passed; the iOS Simulator build/test job was cancelled. No current-head iOS build or XCTest success is claimed. Native framework build/linkage and physical-device validation remain outstanding.
- Next: complete the native framework build and package integration, run the full iOS test workflow, then finish the owner-approved merge into `main` after the branch-history scope is confirmed.
