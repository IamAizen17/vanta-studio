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
| App project | `project.yml` defines an iOS app and unit-test target. A macOS Actions run compiled and archived the app, packaged and uploaded an unsigned IPA, and a simulator run passed all 16 XCTest cases. | Explicit XcodeGen Info.plist properties now produce a top-level launch-screen dictionary and the expected iPhone/iPad orientation arrays. Inspecting the IPA revealed XcodeGen's default bundle version was 1.0; the plist now explicitly references MARKETING_VERSION and CURRENT_PROJECT_VERSION and awaits a fresh archive verification. |
| App shell | SwiftUI iPhone tab navigation and iPad sidebar navigation are implemented. Home/Library media rows have combined VoiceOver labels and action hints; review loading states are labelled. | Simulator/device layout validation and full Dynamic Type/VoiceOver/contrast audit are pending. |
| Design system | Centralised semantic colours and shared card/section components exist. | Full component and accessibility audit is pending. |
| Video import | Photos picker and Files importer copy selected videos into app-local Application Support storage. AVFoundation metadata inspection, cached thumbnail generation and a review screen are implemented in source. | Xcode compilation, simulator tests and physical-device validation are pending. FPS is the track's nominal frame rate, not a measured per-frame rate; variable-frame-rate timing is not analysed. The displayed file type is inferred from the filename extension, not parsed as a container signature. |
| Media processing | No encoding engine is connected. | Compression and export are not available. |
| AI/cloud/backend | No inference, auth, entitlement, backend or cloud worker integration exists. | These features remain planned only. |
| Tests | Seven media-library XCTest cases cover source preservation, empty-file rejection, collision-safe imports, staged moves, listing, empty staged-source preservation and path-safe filenames. Nine media-inspection XCTest cases cover formatting and invalid values. A Linux runtime harness also passed core library/model checks using a stub for security-scoped URL APIs. | XCTest has not yet run on an Xcode simulator; the Linux harness does not validate iOS security-scoped access or AVFoundation. |

## 3. Unverified technical risks

| ID | Risk | Status | Required investigation |
|---|---|---|---|
| RISK-001 | HandBrake/libhb iOS build compatibility and dependencies unknown. | Open | Build pinned source for iOS arm64 and link minimal app. |
| RISK-002 | GPL-2.0 obligations may conflict with proprietary distribution. | Open / release blocker | Decide distribution model and audit all dependencies. |
| RISK-003 | VideoToolbox integration with selected HandBrake build unproven. | Open | Inspect interfaces and test hardware encode on device. |
| RISK-004 | iOS may interrupt long-running local encoding. | Open | Implement recovery and test suspend/termination. |
| RISK-005 | Whop purchase flow may be constrained by App Store rules. | Open / release blocker | Review current Apple rules for target storefronts. |
| RISK-006 | Cloud worker provider, hardware and queue undecided. | Open | Benchmark workload and compare persistent workers. |
| RISK-007 | Cloud object storage and retention undecided. | Open | Approve provider, lifecycle and deletion policy. |
| RISK-008 | Cloud quota reset timezone and refund rules unapproved. | Open | Product decision; enforce atomically server-side. |
| RISK-009 | AI model catalogue, licences and device matrix undefined. | Open | Select initial models and test Core ML/Metal compatibility. |
| RISK-010 | Liquid Glass fallback on iOS 16–18 untested. | Open | Availability-gate newer APIs and test minimum OS. |
| RISK-011 | Earlier Actions runs failed at scheme discovery because the workflow parsed only workspace JSON. The revised workflows now handle both JSON shapes and add embedded Bash validation, but no run has verified the revisions. | Open | Execute Test Run and Build iOS IPA on the current PR head; resolve any project, compiler, test or archive failures. |
| RISK-012 | Current bundle identifier `com.vantastudio.app` is provisional and may not be owned/available. | Open | Confirm final identifier before signing, App Store Connect or release. |
| RISK-013 | Photos picker transfer and Files security-scoped copy have not yet been exercised on a physical device. | Open | Test large videos, cancellation, low storage and relaunch on device. |
| RISK-014 | AVFoundation metadata inspection and ImageIO thumbnail generation have not yet been compiled or exercised on iOS. | Open | Run macOS CI; test rotated, variable-frame-rate, audio-less and multi-audio sample videos on device. |
| RISK-015 | The first successful archive reported missing launch-screen configuration and incomplete interface-orientation declarations. A build-setting workaround removed the warning but inspection showed a nested launch-screen dictionary. | Corrected in source with explicit XcodeGen Info.plist properties; verification pending | Rebuild and inspect the final generated Info.plist for a top-level empty UILaunchScreen dictionary plus complete iPhone/iPad orientation arrays; validate layouts on devices. |
| RISK-016 | XcodeGen's generated Info.plist defaulted `CFBundleShortVersionString` to `1.0` despite the project `MARKETING_VERSION` being `0.1.0`. | Fix committed; verification pending | Rebuild and verify Info.plist resolves `$(MARKETING_VERSION)` to `0.1.0` and `$(CURRENT_PROJECT_VERSION)` to `1`. |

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
