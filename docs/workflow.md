# VANTA STUDIO Development Workflow

This document governs human and AI-assisted changes. The source of truth is this document, `task.md`, `docs/design.md`, `docs/engine.md` and `docs/bugs-and-limitations.md`.

## 1. Branch and PR policy

- `main` is the stable baseline.
- The beta 0.1.3 integration was merged from `ui-encoder-013` into `main` through PR #4.
- Continue new work on the active fix branch and record its PR in `task.md`.
- Do not merge without explicit owner approval.
- Do not merge without explicit owner approval.
- Do not force-push or rewrite history.
- Preserve existing user changes. Use isolated branches for risky experiments and integrate only after review.
- Keep PR description and task tracking current.

## 2. AI agent rules

Every human and AI agent must read the root [AGENTS.md](../AGENTS.md) before every task and re-read it when scope changes. It is the mandatory operating contract for context loading, investigation, implementation, security, verification and handoff. Do not rely on chat history or model memory as a substitute.

Before editing: read README and relevant docs; read `task.md`; inspect repository structure, project settings, dependencies and existing code; identify public interfaces/user changes/data risks; confirm scope and acceptance criteria.

During editing: make the smallest coherent change; follow conventions and use real APIs; avoid unnecessary dependencies; do not invent capabilities or mark placeholders as functional; never commit secrets, certificates, provisioning profiles, API keys or user media; never overwrite auth/session data; do not silently change approved product decisions.

After editing: inspect full diff; run formatting/linting where configured; run unit and integration tests; build affected target; validate workflow YAML/scripts; review security/privacy/permissions/retention; update task and limitations; report exact checks and verification gaps.

## 3. Task tracking

Every task has stable ID, scope, status, acceptance criteria, dependencies, implementation notes, test commands/results, changed files and risks.

Statuses: Backlog, Ready, In Progress, Blocked, Done, Deferred. Done requires acceptance criteria and relevant verification. Missing Xcode project, credentials, physical device or service access must be recorded as a blocker or verification limit.

## 4. Commit convention

Use imperative conventional messages:
- `docs: define VANTA design system`
- `feat: add media inspection flow`
- `fix: recover interrupted encode jobs`
- `test: cover encoder configuration validation`
- `ci: add manual iOS IPA workflow`

Keep unrelated changes separate.

## 5. PR requirements

Include summary, motivation, scope/non-goals, decisions, screenshots for UI changes, exact tests/results, risks/rollback and documentation/task updates. Do not auto-merge.

## 6. GitHub Actions

### Test Run

`.github/workflows/test-run.yml` runs on pushes to `main` and `backend-implementation`, pull requests targeting `main`, and manual dispatch. It validates required project files, workflow/XcodeGen YAML structure and accidental credential patterns. The macOS job generates the Xcode project, confirms the shared `VANTAStudio` scheme exists, selects an available iPhone simulator, runs the XCTest suite without code signing, and uploads the result bundle and Xcode log. A skipped or missing run is not a passing build.

### Build iOS IPA

`.github/workflows/manual-ipa.yml` supports:
- Manual `workflow_dispatch` with optional project path and scheme plus Release/Debug configuration.
- A push to `main`, `test-flight` or `backend-implementation` whose commit message contains `[build-ipa]`. Ordinary pushes skip the archive job.

The workflow generates the Xcode project, validates that the selected project/workspace stays inside the checkout, validates the requested shared scheme, archives for generic iOS hardware with signing disabled, verifies the app bundle/executable, packages the IPA, tests ZIP integrity, records build metadata and SHA-256, and uploads the IPA plus metadata. Xcode archive logs are uploaded when available. The workflow uses the macOS runner's default Bash 3.2-compatible syntax.

**Unsigned means unsigned:** the artifact is not TestFlight-ready and is not directly installable until a trusted signing process signs it. Do not add certificates or provisioning profiles to the repository. A signed distribution workflow is a separate release task.

GitHub only exposes the Run workflow button for a workflow file present on the default branch. Until this PR is merged, trigger a build on `backend-implementation` by making a small, intentional commit with `[build-ipa]` in its message. Do not merge the persistent PR merely to enable manual dispatch; merging still requires owner approval.

## 7. iOS build workflow

The app project is defined by `project.yml` and generated with XcodeGen. Install XcodeGen with `brew install xcodegen`. Generate the branded asset images and Xcode project in this order:

```bash
python3 scripts/prepare-assets.py
xcodegen generate --spec project.yml
```

The generated `VANTAStudio.xcodeproj` is ignored by Git; keep `project.yml` as the source of truth. The shared `VANTAStudio` scheme includes the app and unit-test target. CI generates the project before discovering schemes.

For local simulator tests, run `xcodebuild test -project VANTAStudio.xcodeproj -scheme VANTAStudio -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO` using a simulator available in the installed Xcode version.

Confirm bundle ID/deployment target/platforms; ensure deterministic Swift Package resolution if packages are added; use a supported Xcode; build simulator target; run unit tests; validate codecs/thermal/performance on physical devices; configure signing only when distribution requires it.

TestFlight requires Apple signing and App Store Connect configuration; an unsigned IPA is insufficient.

## 8. Versioning

Initial target Beta 0.1.0. Increment build number for each distributable build. Read version/build from bundle metadata. Patch notes are versioned release data. Do not advertise beta functionality before implementation and entitlement checks exist.

## 9. Security

Keep Supabase service-role keys, Resend/Whop secrets, R2 credentials and worker secrets server-side. Use least-privilege GitHub token permissions. Signing assets belong in GitHub Secrets. Pin Actions to reviewed commit SHAs before production hardening. Never log auth tokens, signed URLs, raw media or unnecessary personal data.

## 10. Definition of Done

Acceptance criteria met, relevant target compiles, tests pass, no unrelated edits, errors handled, security/privacy reviewed, docs/task updated, limitations recorded and PR ready for owner review.


## Background encoding and recovery (beta 0.1.3)

Encoding is executed by the local actor-based worker. Before starting an engine, the worker atomically writes an encoding request and engine identifier to the Application Support recovery journal. The app requests a finite iOS background execution lease while a job is active; it does not claim unrestricted or guaranteed background execution.

If iOS expires the lease, Vanta requests engine cancellation and marks the job interrupted. If the process is terminated before that callback completes, the next app launch converts any journal entry still marked running into an interrupted job. Task > Recovery lists interrupted and failed jobs for retry from the beginning. Users can remove individual recovery entries or clear all recoverable entries from Settings; these actions remove journal metadata only and never delete source/output media.

If the output was already finalized but the app stopped before adding the export to History, Task verifies the existing MP4 and restores its History entry without re-encoding. Recovery records are removed only after History persistence succeeds.

The recovery journal stores local file URLs and encoding configuration. It does not upload media or schedule cloud work. iOS may still suspend or terminate the app at any time; users must be told that interrupted work can be restarted, not that background encoding is guaranteed to finish.
