# Bugs Noticed and Current Limitations

**Initial baseline:** Documentation-only starter repository; no Xcode project was detected during initial inspection. This is an evidence-based register. Do not invent bugs. Separate confirmed facts from unverified risks.

## 1. Confirmed repository state

| ID | Finding | Status | Impact |
|---|---|---|---|
| REPO-001 | Repository initially contained a minimal README and no iOS project, source modules, tests or shared scheme. | Resolved as current-state issue; retained as historical baseline | A SwiftUI source tree and XcodeGen project specification now exist. XcodeGen generation and app build are still awaiting macOS verification. |

This was the initial baseline and is no longer the current repository state. A SwiftUI source tree and XcodeGen project specification have since been added.

## 2. Current implementation snapshot

| Area | Current evidence | Limitation |
|---|---|---|
| App project | `project.yml` defines an iOS app and unit-test target. Test Run #157 passed the simulator build and all 21 XCTest cases. IPA #31 successfully archived and packaged version 0.1.0 (build 1); its Info.plist and SHA-256 were inspected. The owner reports that the IPA installs and launches on a real device. | Unsigned archive only; detailed physical-device import, playback and layout validation remain. Bundle identifier is provisional. |
| App shell | SwiftUI iPhone tab navigation and iPad sidebar navigation are implemented. Home/Library media rows have combined VoiceOver labels and action hints; review loading states are labelled. | Simulator/device layout validation and full Dynamic Type/VoiceOver/contrast audit are pending. |
| Design system | Centralised semantic colours and shared card/section components exist. | Full component and accessibility audit is pending. |
| Video import/library | Photos picker, in-app Files picker and external Files Open In events route into the local Application Support library. The in-app picker now advertises dynamically generated movie UTTypes for declared extensions and acquires its security-scoped URL in the synchronous picker callback before starting asynchronous work. External URLs are validated and reuse security-scoped coordinated 1 MiB streaming copies with byte progress, cancellation, capacity preflight and atomic staging finalization; original source files are preserved. The Library supports confirmed deletion of app-owned regular files, rejects external paths and symlinks, and invalidates thumbnails. | Current-head CI and physical-device validation of Files provider handoff remain. Photos transfer progress is indeterminate. FPS is nominal track rate, not per-frame timing; variable-frame-rate timing is not analysed. File type is shown from filename extension, not a parsed container signature. |
| Media processing | NOVA has a native AVAssetReader/AVAssetWriter H.264/AAC pipeline, a quality-profile bitrate planner, and a SwiftUI compression flow with resolution selection, progress, cancellation and sharing. ANVIL has no source in this app repository. | NOVA is experimental and unverified: no Xcode compile, XCTest run or physical-device encode has validated the pipeline, size estimate, output quality, audio sync, thermal behaviour or memory. Single video/audio tracks only; subtitles, HDR preservation, metadata fidelity and VFR edge cases need testing. ANVIL remains blocked pending its separate engine repository and iOS build. |
| AI/cloud/backend | No inference, auth, entitlement, backend or cloud worker integration exists. | These features remain planned only. |
| Tests | The current source contains 55 XCTest cases: 12 media-library, 9 media-inspection, 2 external-file URL, 25 engine-contract and 2 NOVA capability tests. The 24 engine-contract tests pass in a standalone SwiftPM harness on Linux. | No current-head Xcode/iOS Simulator run has executed these 50 tests. The standalone harness validates only copied engine-domain sources and does not prove iOS framework compatibility, Xcode target integration or libhb runtime behaviour. Prior Test Run #157 covers the earlier 21-test revision only. |

The owner has confirmed a real-device installation and app-launch smoke test and has now reported the three UI defects recorded as RISK-018 through RISK-020. Fixes are committed but await a new macOS simulator build and repeat device verification. Photos/Files import correctness, AVFoundation inspection, thumbnail generation, export and long-running processing still require device testing.

## 3. Unverified technical risks

| ID | Risk | Status | Required investigation |
|---|---|---|---|
| RISK-001 | HandBrake 1.11.2 has no first-class iOS target in the pinned source. Darwin configuration selects macOS platform sources, Metal shaders, macOS deployment flags and a broad desktop dependency graph. | Open / iOS build blocker | Create a controlled iPhoneOS arm64 build driver in the owner-controlled engine repository; prune unsupported modules; build all dependencies statically and prove a device transcode. |
| RISK-002 | GPL-2.0 obligations may conflict with proprietary distribution. | Open / release blocker | Decide distribution model and audit all dependencies. |
| RISK-003 | HandBrake's existing VideoToolbox encoder and availability helpers are in `libhb/platform/macosx`; `work.c` selects them under a broad Apple guard. The implementation is not proven on iOS. | Open / port required | Add an iOS-specific VideoToolbox work object or an explicitly shared Apple implementation with iOS availability checks; query encoder properties at runtime and validate on physical hardware. |
| RISK-004 | iOS may interrupt long-running local encoding. | Open | Implement recovery and test suspend/termination. |
| RISK-005 | Whop purchase flow may be constrained by App Store rules. | Open / release blocker | Review current Apple rules for target storefronts. |
| RISK-006 | Cloud worker provider, hardware and queue undecided. | Open | Benchmark workload and compare persistent workers. |
| RISK-007 | Cloud object storage and retention undecided. | Open | Approve provider, lifecycle and deletion policy. |
| RISK-008 | Cloud quota reset timezone and refund rules unapproved. | Open | Product decision; enforce atomically server-side. |
| RISK-009 | AI model catalogue, licences and device matrix undefined. | Open | Select initial models and test Core ML/Metal compatibility. |
| RISK-010 | Liquid Glass fallback on iOS 16–18 untested. | Open | Availability-gate newer APIs and test minimum OS. |
| RISK-011 | Earlier Actions runs failed at scheme discovery because the workflow parsed only workspace JSON. The revised workflows now handle both JSON shapes and embedded Bash validation. | Resolved for current branch | Test Run #157 passed repository checks, XcodeGen, scheme discovery, simulator build and 21 XCTest cases. IPA #31 passed archive/package validation. |
| RISK-012 | Current bundle identifier `com.vantastudio.app` is provisional and may not be owned/available. | Open | Confirm final identifier before signing, App Store Connect or release. |
| RISK-013 | Photos picker transfer and Files security-scoped copy have not yet been exercised on a physical device. | Open | Test large videos, cancellation, low storage and relaunch on device. |
| RISK-014 | AVFoundation metadata inspection and ImageIO thumbnail generation compile in the simulator target; model formatting tests pass. | Physical-device validation open | Test rotated, variable-frame-rate, audio-less and multi-audio sample videos on device. |
| RISK-015 | The first archive exposed missing launch-screen and orientation metadata. | Resolved in IPA #26 | Inspected the packaged Info.plist and confirmed a top-level UILaunchScreen dictionary plus iPhone/iPad orientation arrays. Device layout checks remain under UI-002. |
| RISK-016 | XcodeGen initially emitted a default bundle version of 1.0 instead of project version 0.1.0. | Resolved in IPA #26 | Inspected the packaged Info.plist and verified version 0.1.0 and build 1. |
| RISK-017 | The initial IPA did not include a branded app icon. | Fix implemented; archive verification pending | AppIcon asset catalog and app target setting now exist; Test Run must compile the asset catalog. Do not create an IPA solely for this check. |
| RISK-018 | Owner reported stale thumbnail/metadata when opening a different video after dismissing a previous review. | Fix implemented; CI/device verification pending | Review sheets now use media-ID identity, the player is released on dismissal, and thumbnail state is cleared and cancellation-checked before publishing. |
| RISK-019 | Owner reported the iPhone custom dock remained visible and interactive while About was pushed. | Fix implemented; CI/device verification pending | About publishes navigation depth to the phone root shell, which hides the dock while detail navigation is active. |
| RISK-020 | Owner reported Files did not consistently recognise VANTA as a supported video destination/importer, and external Open In events were not routed into the import pipeline. | Fix implemented; CI/device verification pending | Registered common movie UTIs including MPEG, added root-level onOpenURL routing, resets the adaptive navigation stack to Home, validates local video URLs/types, and reuses the security-scoped coordinated streaming import service. Original files remain untouched. |
| RISK-021 | HandBrake's `libhb/ports.c` includes CoreServices and IOKit power assertions under `__APPLE__`, while the Darwin build adds the macOS platform source set. These assumptions are not an iOS background-processing implementation. | Confirmed source-level port blocker | Gate/remove macOS power-management calls for iOS; keep background execution and cancellation under the VANTA iOS app lifecycle policy. |

## 4. Product limitations to communicate

- AI cards marked Coming Soon are not operational until their engines exist.
- Cloud Render is planned, not operational until backend, storage, queue and worker are deployed.
- Daily quota must be enforced server-side; client counters are not authoritative.
- Local processing should not require network access once app components are available.
- iOS does not guarantee unlimited background execution; recovery is required.
- Codec, container, filter, FPS and hardware support depend on build, OS and device.
- Do not promise AV1, 4K or 120 FPS on every device.
- Output-size prediction is an estimate.
- Processor and RAM details may not be fully exposed by public APIs; show only verified values.
- Unsigned IPA is not TestFlight-ready and cannot be installed as a signed app without an appropriate signing process.

## 5. Bug report template

For each observed bug:
- ID: BUG-NNN
- Title:
- Status: Open / Investigating / Fix in progress / Fixed / Won't fix
- Severity: Critical / High / Medium / Low
- Affected version/build:
- Device and OS:
- Steps to reproduce:
- Expected result:
- Actual result:
- Logs/evidence (redact secrets and personal data):
- Root cause:
- Fix:
- Regression test:
- Related task/PR:

## 6. Update rules

Add only observed bugs or clearly labelled risks. Keep fixed issues with a link to their fix rather than deleting history. Resolve risks only when evidence supports it. Update after tests reveal platform or engine limitations.


| RISK-022 | The first NOVA AVAssetReader/AVAssetWriter implementation is present but has not been compiled against the iOS SDK or exercised on device. | Open / implementation verification blocker | Run current-head macOS XcodeGen/XCTest, then physical-device tests for rotated/VFR inputs, silent and AAC audio, large files, cancellation at each stage, output collisions, duration/dimension/codec verification, memory and thermal limits. Keep NOVA hidden until these pass. |
| RISK-023 | ANVIL cannot be implemented in the app repository because its source/build system must remain in a separate owner-controlled engine repository, which is not currently available through the connected GitHub integration. | Blocked / repository access | Owner creates and shares the separate engine repository; inspect its AGENTS.md, licences, build setup and branch before adding HandBrake source or patches. |


| RISK-024 | NOVA compression UI and bitrate planner have been connected before the AVFoundation pipeline has a current Xcode/device verification pass. | Experimental, verification pending | The UI labels estimates as estimates, reports actual output size and does not claim a size reduction when output is larger. Run the macOS Test Run and physical-device quality/size tests before treating compression as stable. |
| RISK-025 | NOVA's first compression workflow supports only one video track and at most one audio track; subtitle/HDR/multi-track preservation is not implemented. | Known limitation | Reject multi-video and multi-audio input instead of silently dropping tracks. Document remaining format/metadata limitations and test HDR/VFR behaviour before release. |


| RISK-026 | NOVA's prior planner applied a low bits-per-pixel ceiling even in High quality and derived audio targets without measuring the source audio track. | Fix implemented; validation pending | Quality First now uses source track estimated bitrates when available and omits the aggressive pixel-rate ceiling. Confirm on-device output with representative high-motion, grain, HDR and low-bitrate clips; re-encoding remains lossy. |
| RISK-027 | Photos save/delete and persistent export history have not been exercised on a physical device or through current-head Xcode tests. | Implementation added; verification pending | Test first-run add-only permission, denied/revoked permission, read/write/limited access, app relaunch, repeated save attempts, Photos deletion and local-file deletion. |
| RISK-028 | Export history is stored locally in Application Support and references VANTA export paths plus Photos local identifiers. | Known local-only behaviour | History is not synced or backed up to a server. Validate JSON recovery and preserve history records when local/Photos copies are deleted. |


| RISK-029 | Beta 0.1.2 queue, review, export, device diagnostics and bug-report UI changes have not yet passed a fresh iOS build or device regression run. | Implementation pending verification | Run current-head Test Run and IPA workflows. Verify Photos/Files imports auto-open Review Media, queue section switching, output preview seeking, Files export, share sheet, automatic Photos save, permission denial, model-name lookup, process memory reporting and bug-report sharing on iPhone and iPad. |
| RISK-030 | Bug reports are shared by the user through the native share sheet; no direct support backend or automatic issue submission is configured. | Known product limitation | Do not imply reports are uploaded. Configure an approved support endpoint or email destination before claiming direct submission. |
| RISK-031 | Apple device model catalog is a bundled reference and may lag new hardware or contain regional variants with shared marketing names. | Known maintenance requirement | Preserve the raw hardware identifier, show an explicit unknown fallback, and refresh the mapping from maintained hardware identifier references before releases. |

| RISK-032 | Platform presets cannot prevent WhatsApp/YouTube server-side recompression. The StatusDrop chat-resend workflow is undocumented and supported only by limited manual testing. | Documented limitation | Keep the WhatsApp HD workflow advisory/experimental, disclose that Status HD is unsupported by WhatsApp, and validate exports by uploading representative files from current iOS/WhatsApp versions. |
| RISK-033 | NOVA does not automatically split Status videos or convert source frame rate. | Known implementation limitation | Enforce preset duration limits before encoding; do not imply automatic splitting or 60-to-30 FPS conversion. Add a separately tested trim/split pipeline before advertising those capabilities. |
| RISK-034 | AVAssetWriter cannot currently express every YouTube upload bitstream/muxing requirement. | Known implementation limitation | Preserve source FPS, request network-optimized MP4 and configure H.264 High/CABAC/frame reordering/keyframe interval; validate actual output and avoid formal conformance claims. HDR tone mapping and explicit closed-GOP/B-frame-count control remain unsupported.

| RISK-035 | WhatsApp preset file-size ceilings are planner estimates, not strict output caps. AVAssetWriter may produce an output larger than the estimate because scene complexity and encoder behaviour vary. | Known limitation | Display the target as an estimate; measure actual output bytes and validate on physical iOS devices. Add a post-encode size validation/retry or segmentation pipeline before promising a hard limit. |


| RISK-036 | HEVC is now exposed when VideoToolbox reports a compatible encoder, but end-to-end HEVC output and cross-app playback have not yet been validated on physical iPhone/iPad hardware. | Verification required | Run H.264 and HEVC fixtures on supported devices; verify MP4 codec subtype, dimensions, duration, audio synchronisation, cancellation, playback compatibility, memory and thermal behaviour. Do not mark HEVC production-ready until those checks pass. |
