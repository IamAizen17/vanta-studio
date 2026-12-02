# VANTA STUDIO Development Workflow

This document governs human and AI-assisted changes. The source of truth is this document, `task.md`, `docs/design.md`, `docs/engine.md` and `docs/bugs-and-limitations.md`.

## 1. Branch and PR policy

- `main` is the stable baseline.
- The long-lived working PR is titled **test flight**, from `test-flight` into `main`.
- Keep development changes on `test-flight` until the owner requests a replacement PR.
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

Runs on pushes to main/test-flight, PRs targeting main and manual dispatch. It validates required docs and workflow YAML. When an Xcode project/workspace and shared scheme exist, it runs iOS Simulator tests on macOS and uploads result bundle. Until then it reports the iOS stage as skipped, not passed.

### Manual IPA Builder

Accepts optional project/workspace path, scheme and configuration. Uses macOS/Xcode, archives for generic iOS device and packages an unsigned IPA artifact by default. Unsigned IPA is not TestFlight-ready. Signing assets must be stored in GitHub Secrets/environments and are not part of this initial workflow.

On the persistent `test-flight` branch, a push whose commit message contains `[build-ipa]` runs the archive job. Ordinary pushes create a skipped job and do not archive. This provides a branch-local build path without merging the PR. The manual Run workflow button still requires the workflow file to exist on the default branch; merge only with explicit owner approval.

## 7. iOS build workflow

The app project is defined by `project.yml` and generated with XcodeGen. Install XcodeGen with `brew install xcodegen`, then run `xcodegen generate --spec project.yml`. The generated `VANTAStudio.xcodeproj` is ignored by Git; keep `project.yml` as the source of truth. The shared `VANTAStudio` scheme includes the app and unit-test target. CI generates the project before discovering schemes.

For local simulator tests, run `xcodebuild test -project VANTAStudio.xcodeproj -scheme VANTAStudio -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO` using a simulator available in the installed Xcode version.

Confirm bundle ID/deployment target/platforms; ensure deterministic Swift Package resolution if packages are added; use a supported Xcode; build simulator target; run unit tests; validate codecs/thermal/performance on physical devices; configure signing only when distribution requires it.

TestFlight requires Apple signing and App Store Connect configuration; an unsigned IPA is insufficient.

## 8. Versioning

Initial target Beta 0.1.0. Increment build number for each distributable build. Read version/build from bundle metadata. Patch notes are versioned release data. Do not advertise beta functionality before implementation and entitlement checks exist.

## 9. Security

Keep Supabase service-role keys, Resend/Whop secrets, R2 credentials and worker secrets server-side. Use least-privilege GitHub token permissions. Signing assets belong in GitHub Secrets. Pin Actions to reviewed commit SHAs before production hardening. Never log auth tokens, signed URLs, raw media or unnecessary personal data.

## 10. Definition of Done

Acceptance criteria met, relevant target compiles, tests pass, no unrelated edits, errors handled, security/privacy reviewed, docs/task updated, limitations recorded and PR ready for owner review.
