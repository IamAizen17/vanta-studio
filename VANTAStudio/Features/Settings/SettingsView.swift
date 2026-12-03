import Darwin
import SwiftUI
import UIKit

struct SettingsView: View {
    @State private var isClearHistoryConfirmationPresented = false
    @State private var historyAlertMessage: String?
    @State private var recoverableJobCount = 0
    @State private var isClearRecoveryConfirmationPresented = false
    @State private var recoveryAlertMessage: String?
    @State private var versionTapCount = 0
    @State private var versionTapWindowStart = Date()
    @State private var developerUnlockMessage: String?
    @AppStorage("vanta.developerTools.unlocked") private var developerToolsUnlocked = false
    @ObservedObject private var auth = AuthSessionStore.shared

    var body: some View {
        List {
            Section {
                NavigationLink {
                    AboutView()
                } label: {
                    Label("About Vanta Studio", systemImage: "info.circle")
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
                LabeledContent("Version", value: "Beta \(AppVersion.marketingVersion)")
                Button {
                    handleVersionTap()
                } label: {
                    LabeledContent("Build Number", value: AppVersion.buildNumber)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Build information.")
                if developerToolsUnlocked {
                    NavigationLink {
                        DeveloperToolsView()
                    } label: {
                        Label("Developer Tools", systemImage: "wrench.and.screwdriver")
                    }
                }
                LabeledContent("Platform", value: "iOS")
                LabeledContent("Local library", value: "On device")
            } header: {
                Text("Information")
            }

            Section {
                Button(role: .destructive) {
                    isClearHistoryConfirmationPresented = true
                } label: {
                    Label("Clear History", systemImage: "clock.arrow.circlepath")
                }
                Text("Removes compression history records only. Exported videos and copies saved in Photos are kept.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
                Button(role: .destructive) {
                    isClearRecoveryConfirmationPresented = true
                } label: {
                    HStack {
                        Label("Clear Recovery", systemImage: "trash")
                        Spacer()
                        Text(String(recoverableJobCount))
                            .foregroundStyle(VANTATheme.textTertiary)
                            .monospacedDigit()
                    }
                }
                .disabled(recoverableJobCount == 0)
                Text("Removes interrupted, failed and completed recovery entries only. Active jobs and video files are kept.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            } header: {
                Text("Data")
            }

        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await auth.refreshSessionState()
            await refreshRecoveryCount()
        }
        .alert("Developer Tools", isPresented: Binding(
            get: { developerUnlockMessage != nil },
            set: { if !$0 { developerUnlockMessage = nil } }
        )) {
            Button("OK", role: .cancel) { developerUnlockMessage = nil }
        } message: {
            Text(developerUnlockMessage ?? "")
        }
        .confirmationDialog(
            "Clear compression history?",
            isPresented: $isClearHistoryConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Clear History", role: .destructive) {
                Task {
                    do {
                        try await NOVAExportHistoryStore.shared.clearHistory()
                        historyAlertMessage = "Your compression history has been cleared. Exported videos and Photos copies were not deleted."
                    } catch {
                        historyAlertMessage = "VANTA could not clear compression history. \(error.localizedDescription)"
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears the History list only. It does not delete exported video files or videos saved in Photos.")
        }
        .alert("History", isPresented: Binding(
            get: { historyAlertMessage != nil },
            set: { if !$0 { historyAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { historyAlertMessage = nil }
        } message: {
            Text(historyAlertMessage ?? "")
        }
        .confirmationDialog(
            "Clear recovery entries?",
            isPresented: $isClearRecoveryConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button("Clear Recovery", role: .destructive) {
                Task { await clearRecoveryEntries() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes interrupted, failed and completed recovery records only. It does not interrupt active encoding or delete original videos or completed output files.")
        }
        .alert("Recovery", isPresented: Binding(
            get: { recoveryAlertMessage != nil },
            set: { if !$0 { recoveryAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { recoveryAlertMessage = nil }
        } message: {
            Text(recoveryAlertMessage ?? "")
        }
    }

    private func refreshRecoveryCount() async {
        do {
            let records = try await EncodingJobRecoveryStore.shared.recoverableJobs()
            recoverableJobCount = records.count
        } catch {
            recoveryAlertMessage = "Could not load recovery entries: \(error.localizedDescription)"
        }
    }

    private func clearRecoveryEntries() async {
        do {
            let removedCount = try await EncodingJobRecoveryStore.shared.clearRecoverableJobs()
            await refreshRecoveryCount()
            recoveryAlertMessage = removedCount == 0
                ? "There were no recovery entries to remove."
                : "Removed \(removedCount) recovery entries. Video files were not deleted."
        } catch {
            recoveryAlertMessage = "Could not clear recovery entries: \(error.localizedDescription)"
        }
    }

    private func handleVersionTap() {
        let now = Date()
        if now.timeIntervalSince(versionTapWindowStart) > 3 {
            versionTapCount = 0
            versionTapWindowStart = now
        }
        versionTapCount += 1
        if versionTapCount >= 7 {
            developerToolsUnlocked.toggle()
            versionTapCount = 0
            developerUnlockMessage = developerToolsUnlocked
                ? "Developer Tools are now available in Settings."
                : "Developer Tools have been hidden. Tap the build number seven times to show them again."
        }
    }
}

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Vanta Studio")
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
                Text("Vanta Studio is in early beta. Processing features will be enabled only after their underlying engines pass validation.")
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
                ZStack(alignment: .leading) {
                    LinearGradient(
                        colors: [VANTATheme.surfaceRaised, VANTATheme.backgroundSecondary, VANTATheme.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .stroke(VANTATheme.cyan.opacity(0.18), lineWidth: 1)
                        .frame(width: 190, height: 190)
                        .offset(x: 230, y: -65)
                    Circle()
                        .stroke(VANTATheme.blue.opacity(0.2), lineWidth: 1)
                        .frame(width: 130, height: 130)
                        .offset(x: 255, y: -35)
                    VStack(alignment: .leading, spacing: 10) {
                        Image("VANTABrandMark")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        Text("Vanta Studio")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Precision video processing, built for creators.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(VANTATheme.textSecondary)
                        Text(AppVersion.display.uppercased())
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundStyle(VANTATheme.cyan)
                    }
                    .padding(22)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(VANTATheme.border, lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: 9) {
                    Label("THE WORKSPACE", systemImage: "rectangle.3.group")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(VANTATheme.cyan)
                    Text("A focused home for your video workflow.")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Vanta Studio brings video inspection, a private on-device media library, encoding profiles and video compression into one native iOS workspace.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Text("Your imported originals remain separate from VANTA exports. Compression creates a new output file and does not overwrite the source.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                .padding(18)
                .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                HStack(alignment: .top, spacing: 12) {
                    aboutCapability("On-device library", detail: "Local media management", symbol: "externaldrive")
                    aboutCapability("Video compression", detail: "Local video processing", symbol: "waveform.path")
                }

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(VANTATheme.amber)
                    Text("VANTA is in beta. Account sign-in and local video compression are being stabilized. Cloud rendering is not enabled in this build.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                .padding(15)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VANTATheme.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                ToxxicCreditPanel()
            }
            .padding(20)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("About the App")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func aboutCapability(_ title: String, detail: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(VANTATheme.cyan)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(VANTATheme.textTertiary)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .padding(15)
        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(VANTATheme.border, lineWidth: 1))
    }
}

private struct ToxxicCreditPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [VANTATheme.surfaceRaised, VANTATheme.backgroundSecondary, VANTATheme.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(
                    AngularGradient(
                        colors: [VANTATheme.cyan.opacity(0.05), VANTATheme.cyan.opacity(0.75), VANTATheme.blue.opacity(0.5), VANTATheme.cyan.opacity(0.05)],
                        center: .center
                    ),
                    lineWidth: 1.2
                )
                .rotationEffect(.degrees(isAnimating ? 360 : 0))
                .padding(1)
            Circle()
                .fill(VANTATheme.cyan.opacity(0.09))
                .frame(width: 150, height: 150)
                .blur(radius: 34)
                .offset(x: 150, y: -18)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("CREATOR", systemImage: "sparkle")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(VANTATheme.cyan)
                    Spacer()
                    Text("Vanta Studio")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(VANTATheme.textTertiary)
                }
                Text("Made by")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.textSecondary)
                Text("Toxxic Tech")
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .foregroundStyle(VANTATheme.textPrimary)
                Text("Designed and engineered for creators.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
            .padding(21)
        }
        .frame(maxWidth: .infinity, minHeight: 154, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(VANTATheme.border, lineWidth: 1))
        .onAppear {
            guard !reduceMotion else { return }
            isAnimating = true
        }
        .animation(
            reduceMotion ? nil : VANTATheme.motionAmbient,
            value: isAnimating
        )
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

private struct DeviceInformationRowModel: Identifiable {
    let title: String
    let value: String
    let symbol: String

    var id: String { title }
}

private struct DeviceInformationSectionCard: View {
    let title: String
    let symbol: String
    let rows: [DeviceInformationRowModel]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label(title.uppercased(), systemImage: symbol)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(VANTATheme.cyan)
                .padding(.bottom, 12)

            ForEach(rows) { row in
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: row.symbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(VANTATheme.textTertiary)
                        .frame(width: 20)
                    Text(row.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(VANTATheme.textSecondary)
                    Spacer(minLength: 12)
                    Text(row.value)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                }
                .padding(.vertical, 11)
                .accessibilityElement(children: .combine)

                if row.id != rows.last?.id {
                    Rectangle()
                        .fill(VANTATheme.border.opacity(0.7))
                        .frame(height: 1)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(VANTATheme.border, lineWidth: 1)
        }
    }
}

struct DeviceInformationView: View {
    @State private var snapshot = DeviceInformationSnapshot.current()
    @State private var copied = false

    private var deviceRows: [DeviceInformationRowModel] {
        [
            .init(title: "Model", value: snapshot.modelName, symbol: "iphone"),
            .init(title: "Operating system", value: snapshot.operatingSystem, symbol: "gear")
        ]
    }

    private var hardwareRows: [DeviceInformationRowModel] {
        [
            .init(title: "Installed RAM", value: snapshot.physicalMemory, symbol: "memorychip"),
            .init(title: "Total storage", value: snapshot.totalStorage, symbol: "internaldrive"),
            .init(title: "Available storage", value: snapshot.availableStorage, symbol: "externaldrive"),
            .init(title: "Thermal state", value: snapshot.thermalState, symbol: "thermometer")
        ]
    }

    private var applicationRows: [DeviceInformationRowModel] {
        [
            .init(title: "App version", value: snapshot.appVersion, symbol: "app")
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .leading) {
                    LinearGradient(
                        colors: [VANTATheme.surfaceRaised, VANTATheme.backgroundSecondary, VANTATheme.surface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Circle()
                        .stroke(VANTATheme.cyan.opacity(0.18), lineWidth: 1)
                        .frame(width: 180, height: 180)
                        .offset(x: 230, y: -58)
                    Circle()
                        .stroke(VANTATheme.blue.opacity(0.2), lineWidth: 1)
                        .frame(width: 124, height: 124)
                        .offset(x: 260, y: -30)
                    VStack(alignment: .leading, spacing: 9) {
                        Image(systemName: "iphone.gen3")
                            .font(.system(size: 25, weight: .medium))
                            .foregroundStyle(VANTATheme.cyan)
                            .frame(width: 52, height: 52)
                            .background(VANTATheme.cyan.opacity(0.10), in: RoundedRectangle(cornerRadius: 15))
                        Text("DEVICE INFORMATION")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(VANTATheme.cyan)
                        Text(snapshot.modelName)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                        Text("Hardware, system and VANTA application details.")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(VANTATheme.textSecondary)
                        Text(snapshot.appVersion.uppercased())
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundStyle(VANTATheme.textTertiary)
                    }
                    .padding(22)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(VANTATheme.border, lineWidth: 1)
                }

                DeviceInformationSectionCard(title: "Device", symbol: "iphone", rows: deviceRows)
                DeviceInformationSectionCard(title: "Hardware", symbol: "cpu", rows: hardwareRows)
                DeviceInformationSectionCard(title: "Application", symbol: "app", rows: applicationRows)

                Button {
                    UIPasteboard.general.string = snapshot.copyText
                    copied = true
                } label: {
                    Label(
                        copied ? "Copied Device Report" : "Copy Device Information",
                        systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(VANTATheme.background)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 15))
                }
                .accessibilityHint("Copies the current device and application report to the clipboard.")

                Text("Values are reported by iOS and may change with storage use or device thermal conditions.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedReleaseID = AppVersion.buildNumber
    @State private var selectedCategory: PatchNoteCategory = .new
    private let releases: [PatchNoteRelease] = [
        PatchNoteRelease(id: "7", title: "0.1.3 (7)", entries: [
            PatchNoteEntry(id: "b7-new-advanced-encoder", category: .new, title: "Advanced encoder controls", detail: "Set a custom video bitrate, choose AAC audio bitrate and omit source audio when needed. Settings are validated before encoding."),
            PatchNoteEntry(id: "b7-new-recovery", category: .new, title: "Interrupted job recovery", detail: "Encoding jobs are journaled locally. If iOS stops a job, it appears in Queue so it can be restarted from the beginning."),
            PatchNoteEntry(id: "b7-improved-onboarding", category: .improved, title: "Animated onboarding and clearer privacy text", detail: "The welcome flow now uses the animated Vanta mark, clearer feature descriptions and accurate local-media/backend boundaries."),
            PatchNoteEntry(id: "b7-improved-motion", category: .improved, title: "Refined app transitions", detail: "Navigation, preset selection and the bottom dock use a shared motion curve with Reduce Motion support."),
        ]),
        PatchNoteRelease(id: "6", title: "0.1.2 (6)", entries: [
            PatchNoteEntry(id: "b6-new-hevc", category: .new, title: "HEVC video output", detail: "HEVC output is available on supported devices. H.264 remains available for broad playback compatibility."),
            PatchNoteEntry(id: "b6-improved-codec", category: .improved, title: "Codec-aware export details", detail: "Choose between the codecs reported by the device and review the selected codec on the export screen."),
            PatchNoteEntry(id: "b6-improved-device", category: .improved, title: "Device Information redesign", detail: "Device Information now uses the same grouped information cards and visual language as About the App and Licenses.")
        ]),
        PatchNoteRelease(id: "5", title: "0.1.2 (5)", entries: [
            PatchNoteEntry(id: "b5-new-onboarding", category: .new, title: "First-launch introduction", detail: "A guided welcome, product overview and data-handling explanation now appear the first time VANTA is opened."),
            PatchNoteEntry(id: "b5-new-clear-history", category: .new, title: "Clear History", detail: "Settings can clear local compression history records without deleting exported videos or Photos copies."),
            PatchNoteEntry(id: "b5-improved-brand", category: .improved, title: "Animated VANTA branding", detail: "The Home wordmark now has a restrained animated glow."),
            PatchNoteEntry(id: "b5-improved-motion", category: .improved, title: "Smoother page transitions", detail: "Tab changes and onboarding steps use eased transitions with reduced-motion support.")
        ]),
        PatchNoteRelease(id: "4", title: "0.1.2 (4)", entries: [
            PatchNoteEntry(id: "b4-fixed-preset-dock", category: .fixed, title: "Preset navigation dock", detail: "The Presets screen now reports its navigation depth so the bottom dock stays hidden while the page is open."),
            PatchNoteEntry(id: "b4-fixed-balanced", category: .fixed, title: "Balanced compression bitrate", detail: "Balanced now uses a lower pixel-rate ceiling than Standard, restoring distinct output targets."),
            PatchNoteEntry(id: "b4-improved-landscape", category: .improved, title: "Landscape workspace", detail: "The compressor and home tools now use wider, multi-column layouts when horizontal space is available."),
            PatchNoteEntry(id: "b4-improved-about", category: .improved, title: "About the App redesign", detail: "Updated app information and an animated creator credit panel with Reduce Motion support."),
            PatchNoteEntry(id: "b4-improved-licenses", category: .improved, title: "License information", detail: "Updated framework and dependency disclosures to reflect the current project configuration.")
        ]),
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
            PatchNoteEntry(id: "b2-new-history", category: .new, title: "Compression history", detail: "Completed exports are saved locally with original/output sizes and Photos save status."),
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
                            withAnimation(reduceMotion ? nil : VANTATheme.motionQuick) {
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
                            withAnimation(reduceMotion ? nil : VANTATheme.motionQuick) { selectedCategory = category }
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
                        Text("Vanta Studio")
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
        "CoreImage",
        "CoreVideo",
        "Combine",
        "Darwin",
        "Foundation",
        "Photos",
        "PhotosUI",
        "SwiftUI",
        "UIKit",
        "UniformTypeIdentifiers"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("LEGAL & ATTRIBUTION")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(VANTATheme.cyan)
                    Text("Licenses and notices")
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("A current summary of the frameworks and dependencies used by this beta.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                licenseCard(title: "Apple platform frameworks", symbol: "apple.logo") {
                    Text("VANTA uses Apple platform frameworks for its native interface, media handling, Photos integration and system services.")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                    FlowLayoutFallback(items: appleFrameworks)
                }
                licenseCard(title: "Third-party dependencies", symbol: "shippingbox") {
                    Text("VANTA uses the Supabase Swift SDK for authentication. Review its upstream license and third-party notices before redistribution.")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                licenseCard(title: "Video processing", symbol: "waveform.path") {
                    Text("Video processing is performed locally on your device. Your original media is kept separate from the exported file.")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                licenseCard(title: "Vanta Studio source", symbol: "doc.text") {
                    Text("The repository does not currently declare an open-source license. Unless a license is published by the project owner, no permission to reuse, modify or redistribute the source code is granted beyond rights provided by applicable law.")
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.textSecondary)
                }
                Text("This summary describes the dependencies declared by the current project configuration. It is not a substitute for notices required by any future third-party component.")
                    .font(.system(size: 10))
                    .foregroundStyle(VANTATheme.textTertiary)
                    .padding(.horizontal, 3)
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func licenseCard<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(VANTATheme.textPrimary)
            content()
        }
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(VANTATheme.border, lineWidth: 1))
    }
}

private struct FlowLayoutFallback: View {
    let items: [String]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Text(item)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(VANTATheme.cyan)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(VANTATheme.backgroundSecondary, in: RoundedRectangle(cornerRadius: 9))
            }
        }
    }
}

enum AppVersion {
    static var marketingVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.3"
    }
    static var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "7"
    }
    static var display: String {
        "Beta \(marketingVersion) (\(buildNumber))"
    }
}
