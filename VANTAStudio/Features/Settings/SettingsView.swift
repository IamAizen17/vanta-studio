import Darwin
import SwiftUI
import UIKit

struct SettingsView: View {
    @State private var isClearHistoryConfirmationPresented = false
    @State private var historyAlertMessage: String?
    @ObservedObject private var auth = AuthSessionStore.shared

    var body: some View {
        List {
            Section {
                NavigationLink {
                    AccountView()
                } label: {
                    Label("Account", systemImage: "person.crop.circle")
                }
                LabeledContent("Status", value: auth.isSignedIn ? "Signed in" : "Not signed in")
                if let email = auth.email {
                    LabeledContent("Email", value: email)
                }
            } header: {
                Text("Account")
            }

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
                Button(role: .destructive) {
                    isClearHistoryConfirmationPresented = true
                } label: {
                    Label("Clear History", systemImage: "clock.arrow.circlepath")
                }
                Text("Removes compression history records only. Exported videos and copies saved in Photos are kept.")
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textTertiary)
            } header: {
                Text("Data")
            }

            Section {
                Text("AI model downloads require an authenticated VANTA account. Local media import, compression and export remain available without signing in.")
                    .font(.system(size: 12))
                    .foregroundStyle(VANTATheme.textSecondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await auth.refreshSessionState()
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
                        Text("VANTA STUDIO")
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
                    Text("VANTA STUDIO brings video inspection, a private on-device media library, encoding profiles and NOVA compression into one native iOS workspace.")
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
                    aboutCapability("NOVA engine", detail: "Native video encoding", symbol: "waveform.path")
                }

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(VANTATheme.amber)
                    Text("VANTA is in beta. AI model downloads require an account. On-device AI processing is not enabled until its inference pipeline is integrated.")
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
                    Text("VANTA STUDIO")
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
            reduceMotion ? nil : .linear(duration: 18).repeatForever(autoreverses: false),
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
        let total = storage?.volumeTotalCapacity.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) } ?? "Unavailable"
        let availableBytes = storage?.volumeAvailableCapacityForImportantUsage ?? storage?.volumeAvailableCapacity
        let available = availableBytes.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) } ?? "Unavailable"
        let thermal: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = "Nominal"
        case .fair: thermal = "Fair"
        case .serious: thermal = "Serious"
        case .critical: thermal = "Critical"
        @unknown default: thermal = "Unknown"
        }
        return DeviceInformationSnapshot(
            modelName: DeviceModelCatalog.name(for: modelIdentifier),
            operatingSystem: UIDevice.current.systemVersion,
            physicalMemory: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory),
            totalStorage: total,
            availableStorage: available,
            thermalState: thermal,
            appVersion: AppVersion.display
        )
    }
}
