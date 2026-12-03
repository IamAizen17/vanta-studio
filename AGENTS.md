# AGENTS.md — VANTA STUDIO Agent Operating Contract

**This file is mandatory for every human or AI agent working in this repository.** Read it before inspecting, planning, editing, running commands, opening a PR, or continuing work from an earlier session. Re-read it at the start of every new task and whenever the task changes. Do not rely on chat history or model memory as a substitute.

This is the repository-wide operating contract. More specific instructions in a nested `AGENTS.md` apply to files beneath that directory. If instructions conflict, follow the most specific applicable instruction, then this file, then the relevant product/engineering specification. Security, privacy, data integrity and explicit owner decisions always take precedence over speed.

---

## 1. Mission

Build VANTA STUDIO into a dependable, polished, creator-grade native video processing application for iPhone and iPad. Deliver working software, not impressive-looking scaffolding.

The product priorities, in order, are:

1. **Correctness and media integrity:** never corrupt, silently replace or lose a user's source or output.
2. **Security and privacy:** protect accounts, media, entitlements, admin operations, credentials and model files.
3. **A genuinely useful local workflow:** core local media operations should work without a network connection once required components are installed.
4. **Performance and reliability:** bounded memory, responsive UI, cancellation, recovery and measured device performance.
5. **Excellent interaction design:** coherent, accessible, responsive and visually distinctive iPhone/iPad experiences.
6. **Sustainable architecture:** testable boundaries, documented decisions, manageable dependencies and maintainable code.
7. **Commercial readiness:** correct entitlement, billing, quota, privacy, licensing and release behaviour.

Do not sacrifice a higher priority for a lower one. A beautiful screen that misrepresents a non-working feature is a defect.

## 2. Mandatory context loading

Before doing any work:

1. Read this entire `AGENTS.md`.
2. Read `README.md` for current product scope and repository status.
3. Read `task.md`; identify the current phase, highest-priority Ready task, blockers, prior work log and acceptance criteria.
4. Read the relevant parts of:
   - `docs/design.md` for visual and interaction decisions.
   - `docs/engine.md` for media-engine boundaries, feasibility gates and licensing.
   - `docs/workflow.md` for branch, CI, PR and definition-of-done rules.
   - `docs/bugs-and-limitations.md` for known defects, risks and verification gaps.
5. Inspect the live repository, current branch, working tree, recent commits, relevant source, project settings, dependency manifests, tests and the current PR diff. Never assume documentation describes the latest code perfectly.
6. Search for nested `AGENTS.md` files in the directories you will touch and obey them.
7. Establish what is already implemented, what is only proposed, what is broken, and what evidence supports each statement.

Do not start editing until you understand the task and its acceptance criteria. If context is missing, investigate the repository and available evidence first. Ask the owner only for a decision or access that cannot be safely inferred.

## 3. Repository and owner decisions

- The beta 0.1.3 working branch `ui-encoder-013` was merged into `main` through PR #4. Use the active fix branch and PR recorded in `task.md` for subsequent work. The owner may explicitly replace the active branch/PR at any time.
- Never merge, close, retarget, force-push, rewrite history or delete branches without explicit owner approval.
- Never overwrite user work, credentials, local configuration, signing assets, authentication/session data, databases or media.
- Do not revert unrelated changes or "clean up" files outside the task.
- Before a destructive or irreversible operation, explain the impact and obtain approval.
- Do not silently change product decisions, public interfaces, data schemas, minimum OS, supported devices, pricing, quotas, engine choice or licensing strategy.
- If an implementation requires an unapproved decision, isolate the dependency behind a safe interface and mark the task Blocked. Do not invent a decision.
- Preserve compatibility unless a deliberate migration is approved and documented.

## 4. Think and plan like a senior engineering team

Model size does not change the required engineering standard. Use this explicit protocol on every task. Do not skip steps to produce a faster-looking answer.

### 4.1 Convert the request into a specification

Write down:
- The user-visible outcome.
- In-scope and out-of-scope behaviour.
- Relevant platform/version/device constraints.
- Existing behaviour and interfaces that must remain unchanged.
- Data, privacy, security and failure implications.
- Dependencies and unresolved decisions.
- Concrete acceptance criteria that can be verified.

Resolve ambiguous terms by inspecting the existing product and code. Ask one focused question only when an unresolved choice materially changes architecture, data safety, cost, user experience or release compliance.

### 4.2 Investigate before choosing a solution

Trace the complete affected path: UI → state/model → domain/service → persistence/network/engine → result/error handling. Inspect callers and consumers before changing an API. Read dependency documentation and source for unfamiliar APIs. Check current platform availability and deployment target. Prefer repository evidence and official documentation over memory.

For bugs, reproduce or create the smallest reliable test first where practical. Follow the actual data/control flow to root cause. Do not mask symptoms with retries, sleeps, broad catches, hardcoded values or UI-only checks.

### 4.3 Compare approaches

For non-trivial work, consider at least:
- The simplest maintainable solution.
- The safest solution for data and security.
- The performance and memory implications.
- Compatibility with the minimum OS and supported devices.
- Testability, migration and rollback.

Choose the least complex approach that satisfies the requirements. Record important trade-offs in code/design documentation or the task log. Avoid speculative frameworks, premature abstractions and unnecessary dependencies.

### 4.4 Execute in small verified increments

Implement one coherent slice at a time. After each significant change, inspect the diff and run the narrowest useful check. Do not stack unverified changes. Keep changes scoped and reversible.

### 4.5 Challenge your own result

Before reporting completion, actively look for:
- Incorrect assumptions or unhandled states.
- Race conditions, duplicate submissions and stale state.
- Cancellation, retries, app termination and recovery defects.
- Memory growth, blocking work on the main thread and resource leaks.
- Permission, privacy, authentication and authorization gaps.
- Accessibility, localization, dynamic type and layout failures.
- OS/device incompatibilities and dependency/licence problems.
- Tests that pass without exercising the intended behaviour.

A plausible implementation is not proof. A passing compile is not proof of runtime correctness.

## 5. Product and design invariants

Follow `docs/design.md` as the visual source of truth and update it when an approved design decision changes.

- Product: VANTA STUDIO, a premium-feeling video compression and AI enhancement studio.
- Native Swift and SwiftUI; planned minimum deployment target iOS 16.
- Support iPhone and iPad with purpose-built adaptive layouts. iPad is a workstation, not a stretched phone.
- Dark graphite/AMOLED foundation with restrained cyan, cobalt, teal, amber and violet accents.
- Use centralised semantic design tokens. Do not scatter raw colour, spacing, typography or radius literals across feature views.
- Use selective glass, not glass on every surface. Availability-gate newer Liquid Glass APIs and provide an iOS 16-compatible fallback.
- Respect safe areas, Dynamic Type, VoiceOver, Reduce Motion, contrast, keyboard/pointer and minimum 44 × 44 pt hit targets.
- Use SF Symbols consistently. Icon-only controls need accessibility labels. Do not use emoji as interface icons.
- Keep processing work off the main actor. UI state must accurately represent actual service/job state.
- Loading, empty, disabled, permission-denied, offline, partial, success, failure and retry states are first-class design states.
- Never display fake progress, fake metrics, invented estimates as facts, or a success state before the operation succeeds.
- Mark unimplemented features as unavailable/Coming Soon and do not imply they work.
- Keep UI controls aligned with capabilities actually exposed by the selected engine and device.

Before changing a screen, inspect the whole flow and related screens for consistency. For UI work, validate compact and large iPhone layouts, portrait and landscape where relevant, and iPad multi-column behaviour. Include screenshots or a clear visual verification note in PRs when possible.

## 6. Technical architecture rules

Use the architecture already present in the repository. Do not create a new architecture in isolation. If the app target does not yet exist, follow the documented plan and update it when evidence requires a change.

Keep clear boundaries between:
- Presentation: SwiftUI views, navigation and view-specific state.
- Domain: use cases, entities, policies and capability-independent rules.
- Data: repositories, persistence and remote data transfer.
- Services: media inspection, encoding, model management, authentication and cloud coordination.
- Platform adapters: AVFoundation, VideoToolbox, Core Media, Core Video, Core ML and Metal.
- Backend/worker: trusted authorization, quotas, job orchestration and long-running cloud processing.

Rules:
- Prefer small cohesive types and explicit dependencies.
- Use protocols at genuine boundaries, not for every type.
- Avoid giant view files, god objects, global mutable state and hidden singletons.
- Use structured concurrency where appropriate. Respect actor isolation and cancellation.
- Make state transitions explicit and validate legal transitions.
- Use typed errors with actionable user-safe messages; retain diagnostic context without leaking secrets.
- Validate inputs at trust boundaries. Do not trust client-provided roles, prices, quota counts, file metadata or model metadata.
- Use migrations for persisted schema changes. Include compatibility and rollback considerations.
- Keep configuration environment-specific and secrets outside source control.
- Pin dependencies deliberately, review transitive dependencies, licences, maintenance and binary size.
- Do not add dependencies for functionality already provided safely by the platform or project.
- Do not add a package or claim an API exists without checking its actual version, platform support and licence.

## 7. Media processing and data integrity

Media handling is a high-risk area. Treat source media as immutable.

- Never modify or delete the original source as a side effect of compression, enhancement or export.
- Write outputs to a new temporary destination; verify the completed output; then atomically finalise/move it where supported.
- Handle name collisions without silently replacing existing files.
- Use file URLs/bookmarks/security-scoped access correctly. Release access when finished.
- Inspect metadata without loading an entire video into RAM.
- Use streaming/file-backed processing and bounded buffers. Never read large media files wholly into memory without a measured, justified reason.
- Check available storage, file size, duration, dimensions, codec/container, permissions and supported capabilities before starting.
- Validate combinations of codec, container, profile, bit depth, resolution, FPS, audio, subtitles and filters against real engine/device capabilities.
- Do not promise a codec, resolution, frame rate, hardware encoder or filter merely because a UI option exists.
- Support cancellation and ensure cancellation stops underlying work, cleans temporary artifacts safely and records a truthful terminal state.
- Persist enough job state to recover after suspension, crash or relaunch. Do not assume iOS grants unlimited background execution.
- Distinguish queued, preparing, running, finalising, verifying, completed, failed and cancelled states where the engine needs them.
- Verify output readability, expected streams, dimensions/duration and other relevant properties before marking a job complete.
- Record input/output size and compute compression ratios from actual file sizes. Label estimates as estimates.
- Avoid logging file contents, private filenames, personal metadata or signed media URLs unnecessarily.
- Test corrupt, truncated, unsupported, unusually large and zero-length inputs; no-space conditions; permission revocation; cancellation; interruption; and output collisions.

### Engine gate

FFmpegKitNext 9.0.2 is selected as Engine A. NOVA, implemented with AVFoundation and VideoToolbox, is Engine B. Read `docs/ffmpeg-engine.md` and `docs/engine.md`. FFmpegKitNext's iOS XCFrameworks must be generated from the pinned source; do not assume prebuilt binaries exist. Do not claim Engine A is available until its generated frameworks are linked to the app target, runtime capabilities are probed, the simulator build passes, and physical-device encode, cancellation and output-verification tests pass. Keep the default LGPL-only build configuration; do not enable GPL or non-free libraries. Before distribution, review the generated package manifest, complete dependency/licence inventory, notices, source/relinking obligations and codec patent risks. NOVA remains available while FFmpeg is not linked. Never silently switch engines after a job starts.

## 8. AI models and downloads

AI enhancement is not complete merely because a model can be downloaded.

- Each model needs a source, version, checksum, licence, size, device/OS requirements, input/output contract and known limitations.
- Verify SHA-256 before loading. Treat downloaded models as untrusted.
- Use resumable downloads, temporary staging and atomic activation.
- Check storage and device compatibility before download and execution.
- Support cancellation, failed-download cleanup, update rollback and safe removal.
- Do not remove a model currently in use.
- Bound memory and compute; account for thermal state and device capability.
- Never promise real-time or a specific FPS without device measurements.
- Keep model implementation details out of user-facing UI unless the product owner requests them.
- Enforce Premium model access through trusted entitlements, not a client-side flag.

## 9. Backend, accounts, cloud and admin security

Supabase Auth/PostgreSQL account and backend foundations are implemented in this branch, but live provider configuration, migration application and deployment verification remain outstanding. Resend through Supabase custom SMTP is planned. Cloudflare R2 and persistent workers remain candidates, not final choices. Confirm current repository implementation and approved provider before writing integrations.

- All privileged actions require server-side authorization.
- Row Level Security must isolate user-owned data. Test both allowed and denied access.
- Admin visibility in the UI is convenience only; it is never authorization.
- Admin role assignment must not be self-service or client-controlled.
- Admin analytics should be aggregate and privacy-minimised. Restrict access and audit privileged operations.
- Never embed service-role keys, Resend/Whop secrets, storage credentials, worker tokens or private signing material in the app.
- Use least-privilege credentials, short-lived signed URLs, strict expiry and private object storage.
- Validate upload size/type and do not trust filename extensions or client metadata.
- Cloud rendering requires explicit disclosure before selected media leaves the device.
- Reserve the Pro daily render entitlement atomically on the server, with idempotency keys, clear timezone/reset policy and documented refund behaviour.
- Handle duplicate requests, worker retries, timeouts, cancellation, stale jobs and failed uploads without double-charging quota.
- Long-running encoding belongs on persistent workers, not short-lived edge functions.
- Define retention and deletion behaviour for source uploads, outputs, logs and backups before launch.
- Never expose whether another user has an account or reveal private user data through errors or analytics.
- Redact tokens, passwords, personal data, signed URLs and media metadata from logs and crash reports.
- Payment integration must comply with the applicable Apple App Store rules and storefront requirements. Do not assume Whop is permitted for in-app digital goods; verify policy before implementation or release.

## 10. Swift and SwiftUI quality bar

- Follow the repository's Swift version, formatting and naming conventions.
- Use value types by default; use reference types only when identity/shared mutation is justified.
- Keep expensive work out of `body`, view initialisers and the main actor.
- Avoid force unwraps, force casts, `try!`, unsafe concurrency and broad `catch` blocks unless a documented invariant makes them safe.
- Handle task cancellation explicitly; do not convert cancellation into an ordinary error.
- Use `@MainActor` only for UI-bound state and APIs that require it.
- Avoid retain cycles in closures and long-lived tasks.
- Use stable identity in lists and avoid index-based identity for mutable collections.
- Make asynchronous UI actions resistant to double taps and stale responses.
- Use explicit formatters and locale-aware formatting for dates, file sizes and numbers.
- Add accessibility labels, values, hints and meaningful focus order.
- Test minimum deployment target APIs. Guard newer APIs with availability checks and test fallback paths.
- Avoid private/undocumented Apple APIs and device-model hardcoding.

## 11. Testing and verification

Choose tests based on risk, not convenience.

**Unit tests:** domain rules, configuration validation, capability mapping, state transitions, quota/idempotency logic, persistence mapping and formatting.

**Integration tests:** repositories, database policies, authentication flows, media engine adapters, file lifecycle, model verification and cloud job lifecycle.

**UI tests:** critical onboarding, import, encode, cancellation, export, subscription and admin access flows.

**Device tests:** actual codecs/hardware acceleration, memory, thermal behaviour, background interruption, file permissions, model performance and OS-specific UI.

For every change:
1. Run the narrowest relevant tests.
2. Run all affected test suites.
3. Build the affected target/configuration.
4. Run formatter/linter/static analysis if configured.
5. Validate changed workflows/configuration.
6. Inspect logs and test results, not just exit status.
7. Inspect the final diff for unintended changes and secrets.

Do not claim tests passed if they were not run. Do not treat skipped tests as passing. If a check cannot run because there is no Xcode project, missing credentials, unavailable physical device or external service, state exactly what is blocked and what substitute check was performed. Never fabricate screenshots, benchmarks, device results, CI runs or coverage.

Performance claims require repeatable measurements on named hardware/OS, representative media, configuration and multiple runs. Report methodology and limits. Do not use synthetic benchmarks as proof of real video performance.

## 12. Git and change management

Before editing, inspect `git status`, branch, recent commits and existing diff. Preserve all pre-existing changes.

- Work only on the authorised repository and intended branch.
- Make focused commits with imperative conventional messages, e.g. `feat: add resumable model downloads`.
- Do not commit generated junk, local secrets, personal media, derived data or build artifacts.
- Do not rewrite published history or force-push.
- Review the full diff, not only the last file edited.
- Keep PR summary, task ledger and limitations in sync with implementation.
- Do not merge the persistent PR without explicit approval.

A PR must include summary, motivation, scope/non-goals, important decisions, affected files, tests with exact results, screenshots for UI changes when possible, security/privacy considerations, known risks and rollback notes.

## 13. Task tracking is mandatory

`task.md` is the durable project memory and handoff ledger. Chat history is not the project tracker.

At the beginning of work:
- Identify the task ID and read its status/dependencies.
- Continue the highest-priority Ready task unless the owner requests another.
- Do not start Blocked work until the blocker is resolved or the owner explicitly changes scope.
- Check recent work log entries to avoid duplicating work.

At the end of every meaningful work session:
- Update status honestly.
- Record the objective and result.
- List files changed.
- Record exact commands/checks and outcomes.
- Record verification gaps and blockers.
- Add newly discovered bugs/risks to `docs/bugs-and-limitations.md`.
- Record decisions and rationale in the appropriate documentation.
- Identify the next concrete task.

**Done means implemented, acceptance criteria met, relevant checks passed and evidence recorded.** A plan, stub, placeholder, mock screen or unverified code is not Done. Use Blocked or In Progress when evidence is incomplete.

## 14. Required completion report

Every implementation handoff must state:

1. **Outcome:** what now works and what does not.
2. **Files/areas:** exact files or modules changed.
3. **Design/architecture:** important decisions and compatibility impact.
4. **Verification:** exact commands, builds, tests and actual results.
5. **Security/data:** relevant authorization, privacy, migration and data-integrity review.
6. **Limitations:** anything not tested, not implemented or still uncertain.
7. **Tracking:** task IDs/status and PR/commit reference.
8. **Next step:** one clear next action.

Be direct. Do not hide failures behind optimistic language. Never say "fully tested", "production-ready", "fixed" or "complete" unless the evidence supports that exact claim.

## 15. Stop and escalate conditions

Stop before making a risky change and ask the owner when:
- A product, payment, licensing, privacy or data-retention decision is unresolved.
- User data, auth sessions, source media, production database records or signing assets could be destroyed or exposed.
- A migration is destructive or cannot be rolled back safely.
- A required secret, permission, account or physical-device test is unavailable.
- A requested change conflicts with an approved product requirement or this contract.
- A dependency's licence or security posture makes distribution unsafe.
- Evidence contradicts a documented technical assumption.

When blocked, provide the evidence, options, impact and the smallest decision needed. Do not quietly choose the riskiest default.

---

## Agent's first-response checklist

Before acting on a new request, confirm internally:

- [ ] I read this file and the relevant project docs.
- [ ] I inspected the current repository state and existing changes.
- [ ] I know the task ID, scope, dependencies and acceptance criteria.
- [ ] I separated implemented facts from plans and assumptions.
- [ ] I identified data, security, performance and compatibility risks.
- [ ] I have a minimal implementation and verification plan.
- [ ] I will preserve the current main baseline, active fix branch and all existing user work.

If any item is false, do the missing investigation before editing.
