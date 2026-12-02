# Bugs Noticed and Current Limitations

**Initial baseline:** Documentation-only starter repository; no Xcode project was detected during initial inspection. This is an evidence-based register. Do not invent bugs. Separate confirmed facts from unverified risks.

## 1. Confirmed repository state

| ID | Finding | Status | Impact |
|---|---|---|---|
| REPO-001 | Repository initially contained a minimal README and no iOS project, source modules, tests or shared scheme. | Confirmed at initial inspection | App compilation and runtime tests cannot yet be performed. CI must report this accurately. |

Recheck repository before relying on this snapshot.

## 2. Unverified technical risks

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

## 3. Product limitations to communicate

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

## 4. Bug report template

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

## 5. Update rules

Add only observed bugs or clearly labelled risks. Keep fixed issues with a link to their fix rather than deleting history. Resolve risks only when evidence supports it. Update after tests reveal platform or engine limitations.
