import Darwin
import os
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
    let deviceType: String
    let hardwareModel: String
    let operatingSystem: String
    let modelName: String
    let physicalMemory: String
    let availableAppMemory: String
    let totalStorage: String
    let availableStorage: String
    let thermalState: String
    let appVersion: String

    var copyText: String {
        [
            "VANTA STUDIO Device Report",
            "Device: \(deviceType)",
            "Model Identifier: \(hardwareModel)",
            "Model Name: \(modelName)",
            "Operating System: \(operatingSystem)",
            "Installed RAM: \(physicalMemory)",
            "Available to VANTA: \(availableAppMemory)",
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

        let totalBytes: Int64?
        if let capacity = storage?.volumeTotalCapacity {
            totalBytes = Int64(capacity)
        } else {
            totalBytes = nil
        }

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
            deviceType: UIDevice.current.model,
            hardwareModel: modelIdentifier,
            modelName: DeviceModelCatalog.name(for: modelIdentifier) ?? "Unknown Apple device",
            operatingSystem: "iOS \(UIDevice.current.systemVersion)",
            physicalMemory: formattedBytes(Int64(clamping: ProcessInfo.processInfo.physicalMemory)),
            availableAppMemory: os_proc_available_memory() > 0
                ? formattedBytes(Int64(clamping: os_proc_available_memory()))
                : "Unavailable",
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
                LabeledContent("Device", value: snapshot.deviceType)
                LabeledContent("Model name", value: snapshot.modelName)
                LabeledContent("Model identifier", value: snapshot.hardwareModel)
                Text("The model identifier is the hardware code reported by iOS; Apple does not expose a retail model name for every device through a public API.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
                LabeledContent("Operating system", value: snapshot.operatingSystem)
            }

            Section("Hardware") {
                LabeledContent("Installed RAM", value: snapshot.physicalMemory)
                LabeledContent("Available to VANTA", value: snapshot.availableAppMemory)
                LabeledContent("Total storage", value: snapshot.totalStorage)
                LabeledContent("Available storage", value: snapshot.availableStorage)
                LabeledContent("Thermal state", value: snapshot.thermalState)
                Text("Available to VANTA is the current process memory budget reported by iOS, not total free system RAM. iOS manages memory dynamically; this value changes during processing. Storage values describe the device volume available to this app.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            }

            Section("Model Identifier Reference") {
                ForEach(DeviceModelCatalog.entries) { entry in
                    HStack {
                        Text(entry.identifier)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(VANTATheme.textSecondary)
                        Spacer(minLength: 12)
                        Text(entry.name)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(VANTATheme.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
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
        .onAppear {
            snapshot = DeviceInformationSnapshot.current()
        }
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
    case older = "Older"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .new: return "sparkle"
        case .fixed: return "checkmark.circle"
        case .patched: return "shield.lefthalf.filled"
        case .removed: return "minus.circle"
        case .improved: return "arrow.up.right"
        case .older: return "clock.arrow.circlepath"
        }
    }
}

private struct PatchNoteEntry: Identifiable {
    let id: String
    let category: PatchNoteCategory
    let title: String
    let detail: String
}

struct PatchNotesView: View {
    @State private var selectedCategory: PatchNoteCategory = .new

    private let entries = [
        PatchNoteEntry(id: "new-library", category: .new, title: "Private local media library", detail: "Imported videos are stored in the app's local library while the original Files or Photos media remains untouched."),
        PatchNoteEntry(id: "new-inspection", category: .new, title: "Video inspection", detail: "View duration, display resolution, nominal frame rate, video codec and audio-track details."),
        PatchNoteEntry(id: "new-history", category: .new, title: "Compression history", detail: "Completed NOVA exports are saved locally with original/output sizes and Photos save status."),
        PatchNoteEntry(id: "new-storage", category: .new, title: "Storage management", detail: "Review and delete imported VANTA copies, local exports and VANTA-created Photos videos separately."),
        PatchNoteEntry(id: "new-queue-library", category: .new, title: "Queue workspace", detail: "Queue now has dedicated History and Library sections for completed exports and imported media."),
        PatchNoteEntry(id: "new-review-flow", category: .new, title: "Automatic media review", detail: "Newly imported videos open directly in the Review Media workflow."),
        PatchNoteEntry(id: "new-export-screen", category: .new, title: "Export results", detail: "Compare original and exported video, inspect output metadata, scrub the preview, export to Files and share through installed apps."),
        PatchNoteEntry(id: "new-bug-report", category: .new, title: "Bug reporting", detail: "Create a report with reproduction steps and device diagnostics, then share it with the VANTA team."),
        PatchNoteEntry(id: "improved-nova-quality", category: .improved, title: "Quality-first bitrate targeting", detail: "NOVA now uses source track bitrate estimates for Quality First instead of the previous aggressive pixel-rate cap. Re-encoding remains lossy."),
        PatchNoteEntry(id: "new-preview", category: .new, title: "Video preview and thumbnails", detail: "Preview imported clips and reuse locally cached preview frames."),
        PatchNoteEntry(id: "new-device", category: .new, title: "Device information", detail: "Inspect hardware, memory, storage and thermal information, then copy a device report."),
        PatchNoteEntry(id: "fixed-media", category: .fixed, title: "Media switching state", detail: "Opening a different clip now creates an isolated review session so previous metadata and playback state cannot leak into it."),
        PatchNoteEntry(id: "fixed-dock", category: .fixed, title: "Settings navigation dock", detail: "The phone dock is hidden while About and other pushed detail screens are active."),
        PatchNoteEntry(id: "fixed-files", category: .fixed, title: "Files video selection", detail: "The app declares supported video document types and accepts common movie UTIs in the Files picker."),
        PatchNoteEntry(id: "patched-storage", category: .patched, title: "Storage reporting", detail: "Storage information uses the app volume's system-reported capacity and handles unavailable values safely."),
        PatchNoteEntry(id: "patched-thermal", category: .patched, title: "Thermal reporting", detail: "Thermal status is read from the public ProcessInfo API and refreshed when the system reports a thermal-state change."),
        PatchNoteEntry(id: "improved-notes", category: .improved, title: "Categorised patch notes", detail: "Release notes are grouped into New, Fixed, Patched, Removed and Improved, with a separate older-release tab.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PatchNoteCategory.allCases) { category in
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                selectedCategory = category
                            }
                        } label: {
                            Label(category.rawValue, systemImage: category.symbol)
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 10)
                                .foregroundStyle(selectedCategory == category ? VANTATheme.background : VANTATheme.textSecondary)
                                .background(
                                    selectedCategory == category ? VANTATheme.cyan : VANTATheme.surface,
                                    in: Capsule()
                                )
                                .overlay {
                                    Capsule().stroke(
                                        selectedCategory == category ? VANTATheme.cyan : VANTATheme.border,
                                        lineWidth: 1
                                    )
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
                    }
                }
                .padding(.horizontal, VANTATheme.pageInset)
                .padding(.vertical, 12)
            }

            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("VANTA STUDIO")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("\(AppVersion.display) · Workflow Update")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(VANTATheme.cyan)
                    }
                    .padding(.vertical, 6)
                }

                if selectedCategory == .older {
                    Section("Previous Releases") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Beta 0.1.0 · Initial Release")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text("Introduced the VANTA app shell, local media import, media inspection, preview and the first settings/about screens.")
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                    }
                } else {
                    let filtered = entries.filter { $0.category == selectedCategory }
                    if filtered.isEmpty {
                        Section {
                            VStack(spacing: 8) {
                                Image(systemName: selectedCategory.symbol)
                                    .font(.system(size: 22))
                                    .foregroundStyle(VANTATheme.textTertiary)
                                Text("Nothing in this category")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(VANTATheme.textPrimary)
                                Text("There are no \(selectedCategory.rawValue.lowercased()) entries for this release.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(VANTATheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                        }
                    } else {
                        Section(selectedCategory.rawValue) {
                            ForEach(filtered) { entry in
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

private enum AppVersion {
    static var display: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "0.1.2"
        let build = info["CFBundleVersion"] as? String ?? "2"
        return "Beta \(version) (\(build))"
    }
}
