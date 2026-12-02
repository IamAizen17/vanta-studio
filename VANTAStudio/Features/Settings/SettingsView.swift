import Darwin
import SwiftUI
import UIKit

struct SettingsView: View {
    var body: some View {
        List {
            Section {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About VANTA STUDIO", systemImage: "info.circle")
                }
            } header: {
                Text("App")
            }

            Section {
                NavigationLink {
                    StorageManagementView()
                } label: {
                    Label("Storage Management", systemImage: "externaldrive")
                }
                NavigationLink {
                    BugReportView()
                } label: {
                    Label("Report a Bug", systemImage: "ladybug")
                }
                Text("Found a problem? Send a report with reproduction steps and device diagnostics.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
                LabeledContent("Version", value: AppVersion.display)
                LabeledContent("Platform", value: "iOS")
                LabeledContent("Local library", value: "On device")
            } header: {
                Text("Information")
            }

            Section {
                Text("Account, subscription, cloud rendering and admin tools will appear when their secure services are connected.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("VANTA STUDIO")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Precision video processing. Built for creators.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Text(AppVersion.display)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(VANTATheme.cyan)
                }
                .padding(.vertical, 8)
            }

            Section("Resources") {
                NavigationLink("Patch Notes") {
                    PatchNotesView()
                }
                NavigationLink("Device Information") {
                    DeviceInformationView()
                }
                NavigationLink("About the App") {
                    AboutAppView()
                }
                NavigationLink("Licenses") {
                    LicensesView()
                }
            }

            Section {
                Text("VANTA STUDIO is in early beta. Processing features will be enabled only after their underlying engines pass validation.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .preference(key: RootNavigationDepthKey.self, value: 1)
    }
}

struct AboutAppView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Precision video processing. Built for creators.")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(VANTATheme.textPrimary)

                Text("VANTA STUDIO is a native video workspace focused on reliable local media handling, advanced encoding and optional AI-assisted enhancement.")
                    .font(.system(size: 14))
                    .foregroundStyle(VANTATheme.textSecondary)

                Text("Core processing is designed to keep original media safe and run locally. Optional cloud services will be clearly identified before selected media is uploaded.")
                    .font(.system(size: 14))
                    .foregroundStyle(VANTATheme.textSecondary)

                Text("Some features shown in this beta are planned and are not yet available.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.amber)

                VStack(alignment: .leading, spacing: 5) {
                    Text("MADE BY")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.8)
                        .foregroundStyle(VANTATheme.textTertiary)
                    Text("Toxxic")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.cyan)
                    Text("Designed and built with care.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(VANTATheme.border, lineWidth: 1)
                }
                .padding(.top, 8)
            }
            .padding(24)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("About the App")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DeviceInformationSnapshot {
    let modelName: String
    let operatingSystem: String
    let physicalMemory: String
    let totalStorage: String
    let availableStorage: String
    let thermalState: String
    let appVersion: String

    var copyText: String {
        [
            "VANTA STUDIO Device Report",
            "Device model: \(modelName)",
            "Operating System: \(operatingSystem)",
            "Installed RAM: \(physicalMemory)",
            "Total Storage: \(totalStorage)",
            "Available Storage: \(availableStorage)",
            "Thermal State: \(thermalState)",
            "App Version: \(appVersion)"
        ].joined(separator: "\n")
    }

    static func current() -> DeviceInformationSnapshot {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineCapacity = MemoryLayout.size(ofValue: systemInfo.machine)
        let modelIdentifier = withUnsafePointer(to: &systemInfo.machine) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: machineCapacity) {
                String(cString: $0)
            }
        }
        let fileManager = FileManager.default
        let storageURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
        let storage: URLResourceValues?
        if let storageURL {
            storage = try? storageURL.resourceValues(forKeys: [
                .volumeTotalCapacityKey,
                .volumeAvailableCapacityForImportantUsageKey,
                .volumeAvailableCapacityKey
            ])
        } else {
            storage = nil
        }
        let totalBytes: Int64? = storage?.volumeTotalCapacity.map { Int64($0) }
        let availableBytes: Int64?
        if let importantCapacity = storage?.volumeAvailableCapacityForImportantUsage {
            availableBytes = importantCapacity
        } else if let capacity = storage?.volumeAvailableCapacity {
            availableBytes = Int64(capacity)
        } else {
            availableBytes = nil
        }
        func formattedBytes(_ value: Int64?) -> String {
            guard let value, value >= 0 else { return "Unavailable" }
            return ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
        }
        let thermal: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "Nominal"
        case .fair: thermal = "Fair"
        case .serious: thermal = "Serious"
        case .critical: thermal = "Critical"
        @unknown default: thermal = "Unknown"
        }
        return DeviceInformationSnapshot(
            modelName: DeviceModelCatalog.name(for: modelIdentifier) ?? "Unknown Apple device",
            operatingSystem: "iOS \(UIDevice.current.systemVersion)",
            physicalMemory: formattedBytes(Int64(clamping: ProcessInfo.processInfo.physicalMemory)),
            totalStorage: formattedBytes(totalBytes),
            availableStorage: formattedBytes(availableBytes),
            thermalState: thermal,
            appVersion: AppVersion.display
        )
    }
}

struct DeviceInformationView: View {
    @State private var snapshot = DeviceInformationSnapshot.current()
    @State private var copied = false
    var body: some View {
        List {
            Section("Device") {
                LabeledContent("Model", value: snapshot.modelName)
                LabeledContent("Operating system", value: snapshot.operatingSystem)
            }
            Section("Hardware") {
                LabeledContent("Installed RAM", value: snapshot.physicalMemory)
                LabeledContent("Total storage", value: snapshot.totalStorage)
                LabeledContent("Available storage", value: snapshot.availableStorage)
                LabeledContent("Thermal state", value: snapshot.thermalState)
            }
            Section("Application") {
                LabeledContent("App version", value: snapshot.appVersion)
            }
            Section {
                Button {
                    UIPasteboard.general.string = snapshot.copyText
                    copied = true
                } label: {
                    Label(copied ? "Copied Device Report" : "Copy Device Information",
                          systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .tint(VANTATheme.cyan)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Device Information")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { snapshot = DeviceInformationSnapshot.current() }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            snapshot = DeviceInformationSnapshot.current()
        }
    }
}

private enum PatchNoteCategory: String, CaseIterable, Identifiable {
    case new = "New"
    case fixed = "Fixed"
    case patched = "Patched"
    case removed = "Removed"
    case improved = "Improved"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .new: return "sparkle"
        case .fixed: return "checkmark.circle"
        case .patched: return "shield.lefthalf.filled"
        case .removed: return "minus.circle"
        case .improved: return "arrow.up.right"
        }
    }
}
private struct PatchNoteEntry: Identifiable {
    let id: String
    let category: PatchNoteCategory
    let title: String
    let detail: String
}
private struct PatchNoteRelease: Identifiable {
    let id: String
    let title: String
    let entries: [PatchNoteEntry]
}
struct PatchNotesView: View {
    @State private var selectedReleaseID = AppVersion.buildNumber
    @State private var selectedCategory: PatchNoteCategory = .new
    private let releases: [PatchNoteRelease] = [
        PatchNoteRelease(id: "3", title: "0.1.2 (3)", entries: [
            PatchNoteEntry(id: "new-youtube-1440", category: .new, title: "YouTube 1440p SDR preset", detail: "Adds a 1440p upload profile using 16 Mbps at standard frame rates and 24 Mbps above 30 FPS."),
            PatchNoteEntry(id: "new-youtube-4k", category: .new, title: "YouTube 4K SDR preset", detail: "Adds a 2160p upload profile using a 40 Mbps target at standard frame rates and 60 Mbps above 30 FPS."),
            PatchNoteEntry(id: "new-output-name", category: .new, title: "Consistent export filenames", detail: "Compressed files now use the original filename followed by _vantaoptimized."),
            PatchNoteEntry(id: "new-library-tip", category: .new, title: "Library swipe hint", detail: "The Library now explains that swiping left on a video reveals its delete action."),
            PatchNoteEntry(id: "fixed-resolution-bitrate", category: .fixed, title: "Resolution-aware compression", detail: "Restored the pixel-rate bitrate budget so 720p receives a lower video bitrate than 1080p."),
            PatchNoteEntry(id: "fixed-live-library", category: .fixed, title: "Live Recent Media updates", detail: "Recent Media refreshes when VANTA's local library changes and when the app returns to the foreground."),
            PatchNoteEntry(id: "improved-standard-encoding", category: .improved, title: "Previous compression method restored", detail: "Standard compression once again uses VANTA's resolution-aware bitrate calculation instead of preserving the full source bitrate."),
            PatchNoteEntry(id: "improved-release-notes", category: .improved, title: "Version-specific patch notes", detail: "Each release now displays only its own changes. Older release notes are grouped under their matching version and build."),
            PatchNoteEntry(id: "removed-memory-headroom", category: .removed, title: "Available RAM display", detail: "Removed the dynamic available-memory value from Device Information."),
            PatchNoteEntry(id: "removed-model-reference", category: .removed, title: "Model identifier reference", detail: "Device Information now displays the resolved Apple device model name without the hardware identifier catalog.")
        ]),
        PatchNoteRelease(id: "2", title: "0.1.2 (2)", entries: [
            PatchNoteEntry(id: "b2-new-library", category: .new, title: "Private local media library", detail: "Imported videos are stored in VANTA while the original Files or Photos media remains untouched."),
            PatchNoteEntry(id: "b2-new-inspection", category: .new, title: "Video inspection", detail: "View duration, display resolution, nominal frame rate, video codec and audio-track details."),
            PatchNoteEntry(id: "b2-new-history", category: .new, title: "Compression history", detail: "Completed NOVA exports are saved locally with original/output sizes and Photos save status."),
            PatchNoteEntry(id: "b2-new-storage", category: .new, title: "Storage management", detail: "Review and delete imported VANTA copies, local exports and VANTA-created Photos videos separately."),
            PatchNoteEntry(id: "b2-new-queue-library", category: .new, title: "Queue workspace", detail: "Queue has dedicated History and Library sections for completed exports and imported media."),
            PatchNoteEntry(id: "b2-new-review", category: .new, title: "Automatic media review", detail: "Newly imported videos open directly in the Review Media workflow."),
            PatchNoteEntry(id: "b2-new-export", category: .new, title: "Export results", detail: "Compare original and exported video, inspect output metadata, scrub the preview, export to Files and share through installed apps."),
            PatchNoteEntry(id: "b2-new-bug-report", category: .new, title: "Bug reporting", detail: "Create a report with reproduction steps and device diagnostics, then share it with the VANTA team."),
            PatchNoteEntry(id: "b2-new-preview", category: .new, title: "Video preview and thumbnails", detail: "Preview imported clips and reuse locally cached preview frames."),
            PatchNoteEntry(id: "b2-new-device", category: .new, title: "Device information", detail: "Inspect hardware, memory, storage and thermal information, then copy a device report."),
            PatchNoteEntry(id: "b2-improved-quality", category: .improved, title: "Source bitrate preservation", detail: "Quality First used source track bitrate estimates rather than the previous pixel-rate cap."),
            PatchNoteEntry(id: "b2-improved-notes", category: .improved, title: "Categorised patch notes", detail: "Release notes were grouped into New, Fixed, Patched, Removed and Improved categories."),
            PatchNoteEntry(id: "b2-fixed-media", category: .fixed, title: "Media switching state", detail: "Opening a different clip creates an isolated review session so previous metadata and playback state cannot leak into it."),
            PatchNoteEntry(id: "b2-fixed-dock", category: .fixed, title: "Settings navigation dock", detail: "The phone dock is hidden while About and other pushed detail screens are active."),
            PatchNoteEntry(id: "b2-fixed-files", category: .fixed, title: "Files video selection", detail: "The app declares supported video document types and accepts common movie UTIs in the Files picker."),
            PatchNoteEntry(id: "b2-patched-storage", category: .patched, title: "Storage reporting", detail: "Storage information uses the app volume's system-reported capacity and handles unavailable values safely."),
            PatchNoteEntry(id: "b2-patched-thermal", category: .patched, title: "Thermal reporting", detail: "Thermal status is read from ProcessInfo and refreshed when the system reports a thermal-state change.")
        ]),
        PatchNoteRelease(id: "1", title: "0.1.0 (1)", entries: [
            PatchNoteEntry(id: "b1-new-shell", category: .new, title: "VANTA STUDIO initial release", detail: "Introduced the native iPhone and iPad app shell, local video import, media inspection, preview and initial settings/about screens.")
        ])
    ]
    private var selectedRelease: PatchNoteRelease {
        releases.first(where: { $0.id == selectedReleaseID }) ?? releases[0]
    }
    private var filteredEntries: [PatchNoteEntry] {
        selectedRelease.entries.filter { $0.category == selectedCategory }
    }
    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(releases) { release in
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                selectedReleaseID = release.id
                                selectedCategory = .new
                            }
                        } label: {
                            Text(release.title)
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .foregroundStyle(selectedReleaseID == release.id ? VANTATheme.background : VANTATheme.textSecondary)
                                .background(selectedReleaseID == release.id ? VANTATheme.cyan : VANTATheme.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedReleaseID == release.id ? .isSelected : [])
                    }
                }
                .padding(.horizontal, VANTATheme.pageInset)
                .padding(.vertical, 10)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PatchNoteCategory.allCases) { category in
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) { selectedCategory = category }
                        } label: {
                            Label(category.rawValue, systemImage: category.symbol)
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .foregroundStyle(selectedCategory == category ? VANTATheme.background : VANTATheme.textSecondary)
                                .background(selectedCategory == category ? VANTATheme.cyan : VANTATheme.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
                    }
                }
                .padding(.horizontal, VANTATheme.pageInset)
                .padding(.bottom, 8)
            }
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("VANTA STUDIO")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Beta \(AppVersion.marketingVersion) (\(selectedRelease.id))")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(VANTATheme.cyan)
                        Text(selectedRelease.id == AppVersion.buildNumber ? "Current release" : "Release history")
                            .font(.system(size: 11))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    .padding(.vertical, 5)
                }
                if filteredEntries.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: selectedCategory.symbol)
                                .font(.system(size: 22))
                                .foregroundStyle(VANTATheme.textTertiary)
                            Text("No \(selectedCategory.rawValue.lowercased()) changes in this release")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                } else {
                    Section(selectedCategory.rawValue) {
                        ForEach(filteredEntries) { entry in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(entry.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text(entry.detail)
                                    .font(.system(size: 12))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
        .background(VANTATheme.background)
        .navigationTitle("Patch Notes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LicensesView: View {
    private let appleFrameworks = [
        "AVFoundation",
        "AVKit",
        "CoreMedia",
        "CoreTransferable",
        "CryptoKit",
        "ImageIO",
        "PhotosUI",
        "SwiftUI",
        "UIKit"
    ]

    var body: some View {
        List {
            Section("Apple Platform Frameworks") {
                ForEach(appleFrameworks, id: \.self) { framework in
                    Text(framework)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VANTATheme.textPrimary)
                }

                Text("These frameworks are supplied by Apple and are governed by Apple's applicable developer and platform terms.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Third-Party Components") {
                Text("No third-party Swift packages are currently declared in the app project. Applicable notices will be added here before any third-party dependency is distributed.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Encoding Engine") {
                Text("HandBrake/libhb is a planned GPL-2.0 component and is not bundled in this beta. Applicable licence notices and corresponding source information will be provided through the appropriate distribution channel when it is integrated.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }

            Section("Project License") {
                Text("A project-wide source-code license has not been selected. No open-source license is implied by this screen.")
                    .font(.system(size: 13))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum AppVersion {
    static var marketingVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.2"
    }
    static var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "3"
    }
    static var display: String {
        "Beta \(marketingVersion) (\(buildNumber))"
    }
}
