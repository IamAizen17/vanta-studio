# Vanta Studio Design System and Product UI Specification

**Status:** Updated for beta 0.1.3; implementation validation pending  
**Product version target:** Beta 0.1.3  
**Platforms:** iPhone and iPad  
**Minimum deployment target:** iOS 16.0  
**Implementation:** Native SwiftUI

This is the source of truth for the visual language, navigation, screen composition, component behaviour, responsive rules, accessibility and interaction design. If implementation conflicts with this document, record the discrepancy in `task.md` and `docs/bugs-and-limitations.md` rather than silently changing the design.

## 1. Product identity

Vanta Studio is a premium-feeling video processing workspace for creators. Its core experience is reliable local video compression and encoding. AI enhancement and cloud rendering extend the product without making basic local processing dependent on network access.

Brand attributes: precise, capable, modern, creator-focused, premium without being intimidating, colourful without being childish, technical without exposing implementation complexity.

Brand line: **Precision video processing. Built for creators.**

The VANTA mark is a geometric angular V in electric cyan-to-blue over a deep graphite field. Use the shared `VANTABrandMark` asset in the app header and the matching 1024 × 1024 `AppIcon` for the iOS home-screen icon. Keep the mark crisp and high-contrast; do not substitute emoji or unrelated SF Symbols for the brand.

## 2. Visual language

### 2.1 Overall style

Use a deep graphite/AMOLED foundation with controlled colour, layered depth and selective glass treatments. Glass is reserved for floating navigation, transient controls, overlays, contextual toolbars and selected surfaces. Do not turn every card into glass.

### 2.2 Colour tokens

Centralise semantic tokens. These are initial dark-theme values, not literals to duplicate in feature views.

| Token | Initial value | Use |
|---|---|---|
| background.primary | #090D14 | Main canvas |
| background.secondary | #111923 | Secondary areas |
| surface.primary | #151E29 | Cards and grouped controls |
| surface.raised | #1B2A38 | Raised panels |
| text.primary | #F4F7FA | Primary text |
| text.secondary | #A5B4C3 | Supporting text |
| text.tertiary | #788A9B | Metadata |
| accent.cyan | #65D9FF | Primary action and selection |
| accent.blue | #568BFF | Secondary accent |
| accent.teal | #62DDB2 | Success |
| accent.amber | #FFB878 | Premium and warning |
| accent.coral | #FF777F | Errors and destructive actions |
| accent.violet | #B99AFF | AI accent, used sparingly |

Dark mode is the launch baseline. A future light appearance must preserve the same semantic contrast and hierarchy. Never hardcode colours throughout feature screens.

### 2.3 Gradients, typography and spacing

Use gradients for primary calls to action, AI artwork, cloud rendering and meaningful progress. Avoid gradients behind every card.

Use San Francisco and Dynamic Type:
- Display: 30–34 pt semibold.
- Page title: 22–26 pt semibold.
- Section title: 16–18 pt semibold.
- Body: 15–17 pt.
- Supporting: 12–14 pt.
- Metadata: 10–12 pt, with accessibility alternatives.

Use tabular numerals for sizes, percentages, FPS, counters and build numbers. Use a 4-point spacing grid: 4, 8, 12, 16, 20, 24 and 32 pt. Typical horizontal screen inset is 20 pt on compact iPhone and 24 pt on iPad, respecting safe areas. Cards use 16–22 pt radii; compact controls 10–14 pt. Use subtle borders and restrained shadows.

### 2.4 Iconography and glass

Use SF Symbols where possible, with consistent weights. Icon-only controls require VoiceOver labels. Do not use emoji as product icons.

On iOS 26+, use native Liquid Glass APIs where appropriate and availability-gate them. On iOS 16–18, use SwiftUI materials, blur, gradients, highlights and borders as a compatible fallback. Glass belongs on floating navigation, contextual toolbars and overlays, not every content surface.

## 2.5 Motion and transitions

Use one shared motion language for navigation, onboarding, selection and transient surfaces. Navigation uses a restrained spring with no overshoot; small state changes use a short ease-out. Avoid animating layout properties that cause the dock, toolbar or content to fight the navigation stack. The bottom dock exits with a short downward fade and returns from below the safe area. Preset content transitions independently from dock visibility.

The onboarding uses a three-step horizontal transition, a subtle animated Vanta brand mark and explicit progress. Keep titles concise, explain what is available in the current beta, and distinguish local media processing from backend account/profile requests. Honor Reduce Motion by removing continuous rotation, pulsing and movement while retaining state changes and clear feedback.

Use animation only when it communicates a state change. Avoid repeating glows on every screen, large scale bounces, long delays before interaction, and simultaneous animation of nested navigation containers. All motion must remain responsive on the iPhone 11 baseline.

## 3. Platform composition

### iPhone

- Portrait-first three-item bottom navigation: Home, Task and Settings. AI Studio is deferred and is not part of the active beta navigation.
- Navigation controls stay inside safe areas; minimum hit target 44 × 44 pt.
- Content scrolls vertically; bottom navigation remains persistent on primary destinations.
- Use full-screen presentation for preview and focused workflows; sheets for lightweight pickers.
- Keep primary actions reachable above the home indicator.
- Landscape remains usable for video preview and focused processing.

### iPad

The iPad is a workstation, not an enlarged phone:
- Leading sidebar for top-level navigation.
- Central preview/content region.
- Trailing inspector for selected media, encoding settings or job detail.
- Inspector can collapse.
- Use multi-column navigation when width allows.
- Support rotation, Stage Manager, Split View, keyboard and pointer.
- Collapse to fewer columns at narrow window widths.

Use available container width and size classes, not hardcoded device model checks.

## 4. Navigation map

Primary destinations:
1. Home: import, quick tools, recent projects and cloud render.
2. Task: local processing workspace with History, Library and Recovery sections; active job state remains visible in the task workflow.
3. AI Studio: enhancement tools and model library.
4. Settings: account, appearance, processing, storage, notifications, privacy and About.

Secondary destinations:
- Compressor
- Advanced Encoder
- Preset Library and Preset Editor
- Cloud Render setup, job detail and render history
- AI Model Library and model detail
- Processing History and job detail
- Account and subscription management
- About VANTA, Patch Notes, Device Information, About the App, Licenses and Library
- Admin Developer Tools (verified administrators only)

Preserve originating context when navigating back from details.

## 5. Global controls and layout

### Top navigation bar

Leading: back button on pushed screens; otherwise page identity. Centre: title only when it does not duplicate a large heading. Trailing: one or two contextual actions such as notifications, search, overflow or profile. All controls have 44 × 44 pt hit targets.

### Bottom navigation

Order: Home, Task, AI Studio, Settings. Use icon plus short label. Selected item uses cyan and subtle selected surface; unselected items use secondary text. Glass styling is optional and OS-adaptive. Never place destructive actions here. On iPhone, the custom dock is visible only on top-level destinations and must be hidden while a pushed detail screen is active; it must never remain interactive behind a detail page.

### Buttons

- Primary: full-width in narrow forms, 50–56 pt high, cyan/blue high-contrast treatment. Leading icon only when it clarifies the action. Loading state prevents duplicate submissions.
- Secondary: quiet surface or outline for cancel and alternate actions.
- Tertiary: text/icon action for low-priority controls; icon-only requires accessible label.
- Destructive: coral/red semantic style, separated from primary action. Confirm irreversible actions and explain scope.

Disabled controls must be semantically disabled, not merely recoloured. Cards use consistent row structure: leading icon/thumbnail, title and metadata, trailing value/status/chevron. Use dividers inside grouped surfaces.

### Feedback

Use inline validation for forms, banners/toasts for transient non-critical events, alerts for destructive actions and persistent queue state for long jobs. Critical failure must not be communicated only by colour or a disappearing toast.

## 6. Screen-by-screen specification

### 6.1 Welcome and onboarding

Top-to-bottom:
1. VANTA mark centred in upper third.
2. VANTA STUDIO title.
3. Brand line.
4. Hero artwork/gradient in central area.
5. Three short benefits: local processing, advanced encoding, optional AI/cloud tools.
6. Primary “Get Started” button pinned above bottom safe area.
7. “I already have an account” secondary action.
8. Privacy and terms links at bottom.

Do not request Photos permission during onboarding. Use system pickers at the moment of import. Explain account benefits before requesting sign-in.

### 6.2 Authentication

Provide Sign In, Create Account, Forgot Password and verification states.
1. Back control and VANTA mark.
2. Heading and short explanation.
3. Sign in with Apple when configured and supported.
4. Email field.
5. Password field with visibility toggle.
6. Primary submit button.
7. Password recovery/account creation links.
8. Terms and privacy links.

Validate inline. Handle expired sessions and verification. Avoid unnecessarily revealing whether an email is registered. Local processing must not be blocked solely by unavailable network authentication unless a specific account-only service is invoked.

### 6.3 Home dashboard

Order:
1. Header: greeting/page identity left; notifications and profile/avatar right.
2. Hero card with “Make every frame count”, supporting copy and prominent “Import a video”.
3. Two-column Quick Tools grid: Compressor, AI Studio, Advanced Encoder, Presets.
4. Pro-only Cloud Render card. Show server-sourced daily allowance and “Start Cloud Render”. Non-Pro upgrade promotion is optional and must be clearly labelled.
5. Recent Projects heading and “See all”.
6. Recent media rows/cards with thumbnail, filename, output details and status.
7. Persistent bottom tab bar.

Import opens Photos picker and Files option, then a media review step. Cloud card states: available, uploading, queued, rendering, completed, quota used, entitlement unavailable and service unavailable. Never invent quota values.

### 6.4 Media import and review

Navigation: Cancel left, “Review Media” title, Continue right. Show large aspect-preserving preview with play/pause overlay. Metadata block includes filename, duration, dimensions, FPS, size and detected tracks when available. Provide replace-source action. Continue opens selected tool. Corrupt/unsupported input has recoverable error and choose-another-file action. Respect security-scoped Files access and use managed temporary copies only when necessary.

### 6.5 Compressor

Order:
1. Back, “Video Compressor”, overflow menu.
2. Preview panel near top; play control centred; duration/dimensions below or overlaid.
3. Source summary: filename and original size.
4. “Compression Settings” heading and selected preset action.
5. Output container selector.
6. Video codec selector.
7. Resolution segmented choices and custom option.
8. Quality control with current value and contextual help.
9. Optional advanced controls collapsed by default.
10. Estimated output panel: estimated size, original size and estimated savings.
11. Full-width “Start Compression” near bottom.
12. Advanced Encoder link below settings/header.

Clearly label size as an estimate. Distinguish source and output values. Confirm destination and overwrite behaviour before export.

### 6.6 Advanced Encoder

On iPhone use vertically grouped collapsible sections. On iPad put settings in trailing inspector while preview/source remain central.

Sections:
- Output: container, destination, filename.
- Video: codec, encoder implementation, resolution, FPS, pixel format when supported.
- Quality: constant-quality/RF, target bitrate, max bitrate and buffer only when supported.
- Performance: encoder preset, profile, level, hardware/software mode where available.
- Filters: crop, resize, deinterlace, denoise, sharpen and other actual engine filters.
- Audio: track, codec, bitrate, sample rate, channel layout, passthrough where supported.
- Subtitles: preserve, burn-in or remove when supported.
- Metadata: preserve or edit supported fields.
- Advanced: only options actually exposed by active engine.

Changing codec revalidates dependent options. Unsupported combinations are disabled with explanation, never silently ignored.

### 6.7 Task

Top: “Task”, with a segmented History / Library / Recovery switch. Recovery rows are compact and support confirmed swipe-left removal. Settings also provides Clear Recovery.

Each card: thumbnail/media icon, filename, Local/Cloud marker, state, progress bar for active jobs, output summary, reliable elapsed/remaining estimate and overflow menu. Detail offers pause/resume only if truly supported, cancel, retry, show output and error detail. Reordering is only available if scheduler supports it. Do not promise pause/resume without engine proof.

### 6.8 Presets

Header: Presets, search, create. Filters: Built-in, My Presets, Premium. Cards show name, purpose, codec/resolution summary and source. Detail has Apply Preset. Editor groups settings by encoder categories. Menu: duplicate, rename, export, delete. JSON import validates schema/version and rejects unknown/unsafe fields. Premium presets require server-verified entitlement.

### 6.9 AI Studio

Header and Model Library shortcut. Hero explains on-device enhancement. Four feature cards:
- AI Upscaling: improve resolution/detail.
- Frame Interpolation: generate intermediate frames.
- Video Restoration: recover degraded footage.
- AI Denoising: reduce visual noise.

Cards show artwork, explanation, availability and action. Unimplemented tools say “Coming soon” and do not start fake jobs. Available tools proceed through source selection, model compatibility, settings, preview and processing. Warn about device compatibility, heat and performance before expensive jobs.

### 6.10 AI Model Library

Header, search and storage summary. Filters: Available, Installed, Premium. Model cards show purpose, version, download size, storage requirement, compatibility and entitlement. Detail includes description, compatibility, version history, licence, checksum state, download/install/update/remove actions. Downloads support resume, cancellation, SHA-256 verification and insufficient-space handling. Never load unverified model artifacts.

### 6.11 Cloud Render

Pro-only. One daily render entitlement per account. Exact reset timezone remains a decision; UTC calendar day is the current recommendation.

New Render screen:
1. “New Cloud Render” header and Pro indicator.
2. Select Video using Photos/Files.
3. Selected preview and source metadata.
4. Upload constraints and estimated transfer requirements.
5. Settings: codec, resolution, quality, audio and supported options.
6. Server-sourced quota summary.
7. Clear notice that selected media is uploaded for remote processing.
8. “Submit Render Job” primary action.

Job detail states: waiting, uploading, queued, processing, packaging, ready, failed, cancelled, expired. Progress only when worker reports meaningful progress. Show output summary/download, cancellation only while supported, failure reason/retry eligibility and expiry/retention details. Cloud jobs share the Task workspace but have an explicit cloud marker.

### 6.12 History

Header, search and filters for local/cloud, success/failure and date. Rows show thumbnail, filename, date, result, input/output sizes and savings. Detail shows job metadata, engine version and settings snapshot. Re-run validates current capabilities. History metadata does not mean source media is retained.

### 6.13 Settings

Grouped order:
1. Account: profile, email, sign out, subscription.
2. Appearance: system/dark theme, accent, interface style.
3. Customisation: compact controls, animations, app icon and home layout; some may be Premium.
4. Processing: default output, quality, queue and destination.
5. Storage: cache, model storage and cleanup.
6. Notifications: completion, cloud status and announcements.
7. Advertising: ad preferences/privacy controls.
8. Privacy: permissions, data export/deletion, privacy policy.
9. About: Patch Notes, Device Information, About the App, Licenses, Library.
10. Admin-only Developer Tools row, shown only to verified admins.

### 6.14 About VANTA

1. Back button, centred “About VANTA”.
2. Brand card: V mark, VANTA STUDIO, tagline.
3. Dynamic “Beta 0.1.0” and build from bundle metadata.
4. Application rows in this order: Patch Notes, Device Information, About the App, Licenses, Library.
5. Development group with Developer Tools only for admin users.
6. Footer: VANTA STUDIO identity.

Patch Notes: latest first, version/date/build, New, Improvements, Fixes, Known Issues; older versions follow. Use versioned release data.

Device Information: model identifier/display name when available, OS, processor family only when reliable, architecture, system-reported memory, app version/build and actual hardware encoder capabilities. Do not guess specifications.

About the App: description, developer identity, support details once configured, privacy and terms links.

Licenses: complete notices and licence texts required by dependencies.

Library: frameworks, engines and integrations with purpose and documentation links. Library is an inventory; Licenses contains legal text.

### 6.15 Admin Developer Tools

The menu row is absent for non-admins. All admin data/actions require server-side authorization.

Overview metrics:
- Total registered users.
- New signups by day/week/month.
- Active users with documented definition.
- Free versus Pro accounts.
- Subscription conversion/churn where data exists.
- Compression totals/outcomes.
- Cloud render volume, queue depth and failure rate.
- AI feature usage/model downloads.
- Processed duration/bytes, not raw media.
- App version distribution.
- Service health.

Charts include date range and timezone. Never display sample numbers as live metrics.

Management sections: user search/status (no credential access), subscription diagnostics, cloud jobs/workers, analytics/report export, service health, announcements/patch notes, privacy-redacted crash logs, experimental flags and device/encoder diagnostics. Destructive actions require confirmation, audit logging and least privilege. Never expose passwords, tokens, secrets or raw user media.

### 6.16 Subscription and upgrade

Explain Free and Pro clearly. Free: core local compression, standard presets, ads and basic customisation. Pro: ad-free, early beta access, additional customisation, premium AI models, premium presets and one daily cloud render. Display actual price, billing period and renewal terms. Include restore/manage controls where applicable. Whop does not automatically bypass Apple's digital-goods rules; review the purchase flow before implementation.

## 7. States, accessibility and motion

Every interactive screen defines loading, content, empty, error, offline, permission-denied, disabled and success states as relevant. Long jobs persist and recover; iOS background execution is finite.

Support Dynamic Type, VoiceOver, minimum 44 × 44 pt hit targets, adequate contrast, Reduce Motion and Reduce Transparency, keyboard and pointer on iPad. Never use colour alone to communicate status.

Motion is short and purposeful: selection, sheet transitions, progress and completion. Avoid continuous decoration during encoding. Respect Reduce Motion.

## 8. Design acceptance criteria

A screen is complete when hierarchy and placement are implemented, every control has an action and state, iPhone/iPad layouts are intentional, accessibility is checked, tokens are centralised, placeholder data is not presented as live, unfinished features are clearly marked, and it compiles on the minimum deployment target. Capture representative compact and regular screenshots for review.

## 9. Decisions awaiting product-owner confirmation

- Whether sign-in is optional for all app use.
- Exact Free/Pro limits beyond the agreed benefits.
- Cloud quota reset timezone, refund policy, upload limits and retention.
- Light-mode scope.
- Final logo/app icon.
- Support contact and legal URLs.
- Whether Cloud Render is launch scope or later release.


## 6.12 Queue history and storage management

Task includes a persistent Compression History section for completed NOVA exports. Each record shows the source name, completion time, original/output sizes, profile, resolution and Photos save state. A local export can be shared while its VANTA file exists. Removing a VANTA copy must not erase the historical record.

Settings includes Storage Management with separate sections for imported library files, local NOVA exports and VANTA-created Photos assets. Destructive actions require confirmation and state exactly which copy will be removed. Deleting an imported library copy never deletes the original in Photos or Files. Deleting a local export does not delete its Photos copy. Deleting a Photos asset affects only the Photos asset identifier recorded for that VANTA export and requires Photos read/write authorization. Report local storage totals separately from Photos storage, which is managed by iOS.


## 6.17 Beta 0.1.2 workflow update

Task is a single workspace with a segmented **History / Library / Recovery** switch. History contains completed local compression records; Library contains imported VANTA-owned copies; Recovery contains interrupted/failed jobs and completed outputs awaiting History restoration. Recovery entries can be removed without deleting source or output media. About no longer contains Library.

After a successful Photos or Files import, open Review Media automatically. Review Media shows the selected source preview, filename, size and inspected video/audio metadata before the user continues to NOVA.

After NOVA finishes and verifies an output, navigate to a dedicated Export screen. It must show a switchable Original/Exported video preview with a seek slider, actual source/output sizes, calculated savings or size increase, and the output container, codec, audio, dimensions, frame rate, duration, profile and Photos-save state. Provide a Files document-picker export and a native share sheet for installed social/messaging apps. Photos auto-save remains the default; permission failures must be visible and retryable.

Settings includes Storage Management and Report a Bug. Bug reports are assembled locally with reproduction steps and a device report, then passed to the iOS share sheet. Reports are not uploaded automatically and the UI must tell users to remove credentials and personal information from logs.

Device Information maps known iPhone and iPad hardware identifiers to marketing names. Unknown identifiers remain visible and are not guessed. Installed RAM is distinct from the current process memory budget. The "Available to VANTA" value uses Apple's `os_proc_available_memory()` API and is advisory, not a system-wide free-RAM measurement.

The Compressor quick tool is enabled because NOVA is connected. AI Studio, independent Advanced Encoder controls, and Presets remain unavailable until their implementation and engine capabilities exist. NOVA exposes H.264 and HEVC MP4 output only when VideoToolbox reports a compatible system encoder for the device. The compressor lists only runtime-reported codecs, retains optional AAC, automatic encoder selection and source frame-rate preservation, and verifies the output codec before finalising the file.

## 6.16 Platform encoding presets

The Home > Quick Tools > Presets entry opens the built-in profile library. Profiles are grouped by General, WhatsApp and YouTube; selecting one persists the default used by the NOVA compressor. The compressor also exposes a local preset menu so the active profile can be changed without leaving the media workflow.

WhatsApp profiles:
- Status HD · Short: 1080p H.264, approximately 4 Mbps video, AAC up to 128 kbps, source duration limited to 29 seconds. VANTA does not split long videos; longer sources must use another profile or be trimmed first.
- Status HD · Full Length: 1080p H.264 at approximately 4 Mbps, up to 90 seconds. A 90-second output can approach 45–48 MB.
- Status Compatibility: 720p H.264 at approximately 3 Mbps, up to 90 seconds.
- The StatusDrop-inspired chat resend workflow is advisory and experimental. WhatsApp does not document it and does not support HD media for Status. Never describe these presets as disabling WhatsApp compression.

YouTube profiles:
- 1080p SDR: H.264 High, CABAC, frame reordering, 2-second keyframe interval, 8 Mbps for standard frame rates and 12 Mbps above 30 FPS.
- 720p SDR: 5 Mbps for standard frame rates and 7.5 Mbps above 30 FPS.
- Source frame rate is preserved. Audio is capped at the platform profile's recommended ceiling without upsampling lower-bitrate source audio.
- AVAssetWriter is asked to optimize MP4 for network use. The current adapter does not expose every YouTube bitstream requirement (including explicit B-frame count, closed-GOP control, no-edit-list control or HDR tone mapping); profiles are upload-oriented, not a formal conformance guarantee.

The preset is applied through NOVA's existing bitrate planner and AVAssetWriter configuration. A preset's duration limit is validated before the encode action is enabled. Custom user-authored preset persistence/import/export remains a separate task.

- Status HD · Short: 1080p H.264, approximately 4 Mbps video, AAC up to 128 kbps, source duration limited to 29 seconds and a 15.8 MB estimated output target.
- Status HD · Full Length: 1080p H.264 at approximately 4 Mbps, up to 89 seconds and a 60 MB estimated output target.
- Status Compatibility: 720p H.264 at approximately 1.9 Mbps, up to 59 seconds and a 15.8 MB estimated output target.
- These are VANTA bitrate-targeted approximations of StatusDrop's x264 CRF 23/24 profiles, not identical encodes. Duration is enforced; file size is estimated and is not a hard post-encode cap.

## 6.17 Compression profile and release-note refinements

- Standard compression restores the previous resolution-aware pixel-rate bitrate ceiling. For the same source and frame rate, 720p therefore receives a lower target bitrate than 1080p.
- YouTube platform profiles use explicit bitrate targets and bypass the generic pixel-rate ceiling. The source bitrate is never increased.
- YouTube 1440p SDR and 2160p SDR presets use Google's published bitrate ranges.
- Patch notes are grouped by exact app build; selecting an older build displays only that build's notes.
- Photos imports retain the original Photos asset filename. NOVA exports use [original file name]_vantaoptimized.mp4, adding a numeric suffix only when a name already exists.
- The Library footer explains the swipe-left delete gesture. Device Information shows the resolved model name and installed RAM, without the model identifier reference or available-memory value.



## First-launch onboarding and motion

The first app launch presents a three-step introduction: VANTA STUDIO welcome and creator credit, the local video workflow, and a plain-language explanation of current data handling. A segmented progress line indicates progress. Next advances between pages; Start Optimizing persists completion and opens the workspace. The flow must not repeat on subsequent launches unless app data is reset. Motion must respect iOS Reduce Motion.

The current beta stores imported media, export history and NOVA outputs in app-managed local storage. Media processing is local. Photos operations use iOS permissions and are initiated by the user. Bug reports are prepared locally and shared by the user through the system share sheet. There is currently no VANTA account, remote media upload, cloud rendering or backend analytics service. Do not promise future data practices as current behaviour.

Home branding uses a restrained cyan glow animation. Tab selection uses short eased transitions; preserve native NavigationStack back gestures and avoid custom transitions that break navigation or accessibility.

Settings includes Clear History. This action clears NOVA history metadata only and must preserve local export files and Photos copies.


## Device Information visual language

Device Information uses the same editorial hierarchy and grouped-card system as About the App and Licenses. The page begins with a small cyan uppercase eyebrow, a rounded display title and a short secondary description. Device, Hardware & Storage, and Application each appear in their own graphite surface card with a subtle border, a leading SF Symbol and compact key/value rows. Values are right-aligned, selectable where useful and use the same primary/secondary text hierarchy as the About and Licenses screens. The copy-device-report action is a full-width surface row using the same radius, border and spacing tokens. The page uses a centred content column with the same horizontal inset and maximum width as the other About detail pages. It must not fall back to the default grouped List appearance.

## NOVA output codec selection

The compressor offers H.264 (AVC) and HEVC (H.265) only when the active device's VideoToolbox encoder inventory reports that codec. H.264 remains the broad-compatibility default when available; HEVC is selected only when supported by the device. Both outputs use MP4 and optional AAC. Codec selection is disabled while encoding, is validated again by NOVA before the job starts, and is verified against the finished file's actual format description before export. Explain that HEVC playback compatibility varies across receiving apps and devices. Never advertise AV1, ProRes or a codec merely because its identifier exists in a shared contract. Physical-device encode and playback testing is required before describing HEVC as production-ready.

## Device Information visual language

Device Information uses the same branded composition as About the App and Licenses. It is a designed content page, not a default grouped iOS settings list.

- Use a branded hero panel with the same deep-surface gradient, subtle cyan/blue line artwork, rounded 24 pt corners, restrained border and left-aligned hierarchy.
- The hero contains a device symbol, an uppercase cyan eyebrow, the resolved device marketing name, a short description and the current app version/build.
- Present Device, Hardware and Application as separate grouped cards. Each card uses a small uppercase section label with an SF Symbol, consistent 20 pt corner radius, 18 pt internal padding and a subtle border.
- Rows use a 20 pt icon column, a secondary-colour label, a trailing primary-colour value, 11 pt vertical padding and subtle dividers. Values use tabular/rounded numerals where useful and remain selectable.
- The copy-device-report action is a full-width cyan primary control matching the About page's action treatment. Confirm copied state in the label and expose an accessibility hint.
- Keep the content centred with a 760 pt maximum width on iPad and 20 pt outer inset. The page scrolls naturally on compact iPhone screens.
- Keep live device values factual. Refresh thermal state when iOS reports a change; do not infer CPU model, free RAM or unsupported hardware features.
- Respect Dynamic Type, VoiceOver, Reduce Motion and minimum 44 pt hit targets. Do not animate diagnostic values or use decorative motion that competes with the data.



Platform upload presets for WhatsApp and YouTube remain H.264 because their bitrate and compatibility guidance is authored for H.264 output. Selecting either platform preset automatically returns the codec to H.264 when that encoder is available. HEVC selection is available with General presets only. If H.264 is unavailable, the platform preset is blocked with an explicit explanation rather than silently producing a different codec.
