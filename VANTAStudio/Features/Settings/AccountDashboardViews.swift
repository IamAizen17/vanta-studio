import Photos
import SwiftUI
import UIKit

struct ProfileView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @ObservedObject private var auth = AuthSessionStore.shared
    @State private var displayName = ""
    @State private var isSaving = false
    @State private var isSigningOut = false
    @State private var message: String?
    @State private var signOutConfirmation = false

    var body: some View {
        Group {
            if auth.isSignedIn {
                signedInProfile
            } else {
                AccountView()
            }
        }
        .navigationTitle(auth.isSignedIn ? "Profile" : "Account")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await auth.refreshSessionState()
            if auth.isSignedIn {
                await account.refresh()
                displayName = account.profile?.displayName ?? ""
            }
        }
        .alert("Profile", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
        .confirmationDialog(
            "Sign out of Vanta Studio?",
            isPresented: $signOutConfirmation,
            titleVisibility: .visible
        ) {
            Button("Sign Out", role: .destructive) {
                Task {
                    isSigningOut = true
                    defer { isSigningOut = false }
                    do {
                        try await auth.signOut()
                        account.clear()
                    } catch {
                        message = error.localizedDescription
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your local videos and compression history will remain on this device.")
        }
    }

    private var signedInProfile: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR VANTA ID")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundStyle(VANTATheme.cyan)
                    HStack(spacing: 13) {
                        profileAvatar
                        VStack(alignment: .leading, spacing: 4) {
                            Text(account.profile?.displayName ?? "Vanta Member")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text(auth.email ?? account.profile?.email ?? "Signed-in account")
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.textSecondary)
                                .textSelection(.enabled)
                        }
                        Spacer()
                        Label("Active", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(VANTATheme.teal)
                    }
                }

                VANTACard {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack {
                            Label("MEMBERSHIP", systemImage: "crown")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(VANTATheme.cyan)
                            Spacer()
                            Text((account.subscription?.plan ?? "free").uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(VANTATheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(VANTATheme.surface, in: Capsule())
                        }
                        Text((account.subscription?.plan ?? "free").capitalized + " plan")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(VANTATheme.textPrimary)
                        HStack {
                            Text("Subscription status")
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.textSecondary)
                            Spacer()
                            Text((account.subscription?.status ?? "unknown").capitalized)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                        }
                        if let end = account.subscription?.currentPeriodEnd {
                            HStack {
                                Text("Current period ends")
                                    .font(.system(size: 11))
                                    .foregroundStyle(VANTATheme.textSecondary)
                                Spacer()
                                Text(Self.formattedDate(end))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(VANTATheme.textPrimary)
                            }
                        }
                        NavigationLink {
                            PremiumView()
                        } label: {
                            HStack {
                                Text("View membership")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(VANTATheme.cyan)
                        }
                    }
                }

                VANTACard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PROFILE DETAILS")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(VANTATheme.textTertiary)
                        TextField("Display name", text: $displayName)
                            .textInputAutocapitalization(.words)
                            .padding(13)
                            .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        Button {
                            Task {
                                isSaving = true
                                defer { isSaving = false }
                                do {
                                    try await account.updateDisplayName(displayName)
                                    message = "Profile updated."
                                } catch {
                                    message = error.localizedDescription
                                }
                            }
                        } label: {
                            HStack {
                                Spacer()
                                if isSaving { ProgressView() } else { Text("Save Changes") }
                                Spacer()
                            }
                            .font(.system(size: 13, weight: .bold))
                            .frame(minHeight: 44)
                            .foregroundStyle(VANTATheme.background)
                            .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .disabled(isSaving || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || displayName.count > 80)
                    }
                }

                VANTACard {
                    VStack(spacing: 10) {
                        profileRow("Account status", value: "Signed in")
                        Divider().overlay(VANTATheme.border)
                        profileRow("Account role", value: account.profile?.role.capitalized ?? "User")
                        Divider().overlay(VANTATheme.border)
                        profileRow("Member since", value: account.profile?.createdAt.map(Self.formattedDate) ?? "Unavailable")
                        Divider().overlay(VANTATheme.border)
                        profileRow("Account ID", value: account.profile?.id ?? auth.userID ?? "Unavailable")
                    }
                }

                if account.isAdmin {
                    NavigationLink {
                        AdminPanelView()
                    } label: {
                        Label("Admin Panel", systemImage: "lock.shield")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(VANTATheme.cyan)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
                    }
                }

                if let error = account.errorMessage {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundStyle(VANTATheme.amber)
                }

                Button(role: .destructive) {
                    signOutConfirmation = true
                } label: {
                    HStack {
                        Spacer()
                        if isSigningOut {
                            ProgressView()
                        } else {
                            Label("Log Out", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        Spacer()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .frame(minHeight: 48)
                    .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
                }
                .buttonStyle(.plain)
                .disabled(isSigningOut)
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .refreshable {
            await account.refresh()
            displayName = account.profile?.displayName ?? ""
        }
    }

    @ViewBuilder
    private var profileAvatar: some View {
        if let rawURL = account.profile?.avatarURL,
           let url = URL(string: rawURL),
           url.scheme == "https" {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    avatarFallback
                }
            }
            .frame(width: 54, height: 54)
            .clipShape(Circle())
        } else {
            avatarFallback
        }
    }

    private var avatarFallback: some View {
        Image(systemName: "person.crop.circle.fill")
            .font(.system(size: 48))
            .foregroundStyle(VANTATheme.cyan)
            .frame(width: 54, height: 54)
    }

    private func profileRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.system(size: 12, weight: .medium)).foregroundStyle(VANTATheme.textPrimary)
                .multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .padding(.vertical, 3)
    }

    private static func formattedDate(_ value: String) -> String {
        ISO8601DateFormatter().date(from: value).map {
            DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .none)
        } ?? value
    }
}

struct PremiumView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @State private var paymentNotice = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("VANTA MEMBERSHIP")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3).foregroundStyle(VANTATheme.cyan)
                    Text("Choose your access")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Subscriptions and paid features are not available yet. Local compression remains free.")
                        .font(.system(size: 13)).foregroundStyle(VANTATheme.textSecondary)
                }

                VANTACard {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("FREE").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(VANTATheme.textTertiary)
                            Text("₦0").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
                            Text("Local compression and standard tools").font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                        }
                        Spacer()
                        if (account.subscription?.plan ?? "free") == "free" {
                            Text("CURRENT").font(.system(size: 9, weight: .bold)).foregroundStyle(VANTATheme.teal)
                        }
                    }
                }

                VANTACard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("VANTA PRO").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(VANTATheme.cyan)
                                Text("₦2,000").font(.system(size: 31, weight: .bold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
                                Text("per month").font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "crown.fill").font(.system(size: 24)).foregroundStyle(VANTATheme.cyan)
                        }
                        Text("Premium features are being prepared. Subscription checkout is not available in this beta.")
                            .font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                        Button { paymentNotice = true } label: {
                            Text((account.subscription?.plan == "pro" && account.subscription?.status == "active") ? "Manage Subscription" : "Get VANTA Pro")
                                .font(.system(size: 13, weight: .bold)).frame(maxWidth: .infinity, minHeight: 46)
                                .foregroundStyle(VANTATheme.background)
                                .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 13))
                        }
                        .buttonStyle(.plain)
                    }
                }

                VANTACard {
                    Text("CURRENT PLAN").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(VANTATheme.textTertiary)
                    Text((account.subscription?.plan ?? "free").uppercased())
                        .font(.system(size: 19, weight: .bold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
                    Text("Status: \(account.subscription?.status ?? "unknown")")
                        .font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                    if let end = account.subscription?.currentPeriodEnd {
                        Text("Renews or expires: \(end)")
                            .font(.system(size: 11)).foregroundStyle(VANTATheme.textTertiary)
                    }
                    if account.isAdmin {
                        Label("Administrator account.", systemImage: "checkmark.shield.fill")
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(VANTATheme.teal)
                    }
                }
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Premium")
        .navigationBarTitleDisplayMode(.inline)
        .task { await account.refresh() }
        .alert("Payments unavailable", isPresented: $paymentNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Payment checkout is not connected yet. Subscription features will be announced when they are ready.")
        }
    }
}

struct DeveloperToolsView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @ObservedObject private var auth = AuthSessionStore.shared
    @State private var healthStatus = "Not checked"
    @State private var recoverableJobCount = 0
    @State private var historyCount = 0
    @State private var recoveryStatus = "Not checked"
    @State private var storageStatus = "Not checked"
    @State private var photosStatus = "Not checked"
    @State private var isRunningDiagnostics = false
    @State private var diagnosticReport = "Run diagnostics to generate a report."
    @State private var diagnosticSummary = "No diagnostic run yet."
    @State private var deviceSnapshot = DeviceInformationSnapshot.current()

    var body: some View {
        List {
            Section("System") {
                LabeledContent("App version", value: appVersion)
                LabeledContent("Device", value: deviceSnapshot.modelName)
                LabeledContent("Installed RAM", value: deviceSnapshot.physicalMemory)
                LabeledContent("Available storage", value: deviceSnapshot.availableStorage)
                LabeledContent("Thermal state", value: deviceSnapshot.thermalState)
                LabeledContent("iOS", value: ProcessInfo.processInfo.operatingSystemVersionString)
                LabeledContent("Storage write test", value: storageStatus)
                LabeledContent("Photos permission", value: photosStatus)
            }

            Section("Processing") {
                LabeledContent("Recovery journal", value: recoveryStatus)
                LabeledContent("Recoverable jobs", value: recoverableJobCount.formatted())
                LabeledContent("Export history", value: historyCount.formatted())
                Button("Rescan local processing data") {
                    Task { await refreshProcessingStatus() }
                }
            }

            Section("Account and backend") {
                LabeledContent("Session", value: auth.isSignedIn ? "Authenticated" : "Signed out")
                LabeledContent("Account role", value: account.profile?.role ?? "Unknown")
                LabeledContent("Backend reachability", value: healthStatus)
                Button("Refresh session and account") {
                    Task {
                        await auth.refreshSessionState()
                        await account.refresh()
                        await refreshBackendStatus()
                    }
                }
            }

            Section("Diagnostics") {
                Button {
                    Task { await runDiagnostics() }
                } label: {
                    HStack {
                        Text("Run full diagnostics")
                        Spacer()
                        if isRunningDiagnostics {
                            ProgressView()
                        } else {
                            Image(systemName: "stethoscope")
                                .foregroundStyle(VANTATheme.cyan)
                        }
                    }
                }
                .disabled(isRunningDiagnostics)

                Text(diagnosticSummary)
                    .font(.system(size: 11))
                    .foregroundStyle(VANTATheme.textSecondary)

                ShareLink(item: diagnosticReport) {
                    Label("Share diagnostic report", systemImage: "square.and.arrow.up")
                }
                .disabled(isRunningDiagnostics || diagnosticReport == "Run diagnostics to generate a report.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Developer Tools")
        .navigationBarTitleDisplayMode(.inline)
        .preference(key: RootNavigationDepthKey.self, value: 1)
        .task {
            await refreshProcessingStatus()
            await refreshBackendStatus()
            refreshPhotosStatus()
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info["CFBundleVersion"] as? String ?? "Unknown"
        return "\(version) (\(build))"
    }

    private func refreshBackendStatus() async {
        guard let base = auth.apiBaseURL,
              let url = URL(string: "/api/v1/health", relativeTo: base) else {
            healthStatus = "Not configured"
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                healthStatus = "Invalid response"
                return
            }
            healthStatus = http.statusCode == 200 ? "Online" : "HTTP \(http.statusCode)"
        } catch {
            healthStatus = "Unavailable"
        }
    }

    private func refreshProcessingStatus() async {
        do {
            let jobs = try await EncodingJobRecoveryStore.shared.recoverableJobs()
            recoverableJobCount = jobs.count
            recoveryStatus = "Available"
        } catch {
            recoverableJobCount = 0
            recoveryStatus = "Unavailable"
        }
        do {
            historyCount = try await NOVAExportHistoryStore.shared.records().count
        } catch {
            historyCount = 0
        }
    }

    private func refreshPhotosStatus() {
        switch PHPhotoLibrary.authorizationStatus(for: .addOnly) {
        case .authorized: photosStatus = "Allowed"
        case .limited: photosStatus = "Limited"
        case .denied: photosStatus = "Denied"
        case .restricted: photosStatus = "Restricted"
        case .notDetermined: photosStatus = "Not requested"
        @unknown default: photosStatus = "Unknown"
        }
    }

    private func runDiagnostics() async {
        isRunningDiagnostics = true
        defer { isRunningDiagnostics = false }

        await auth.refreshSessionState()
        await account.refresh()
        await refreshBackendStatus()
        await refreshProcessingStatus()
        refreshPhotosStatus()
        deviceSnapshot = DeviceInformationSnapshot.current()

        var lines = [
            "Vanta Studio Diagnostic Report",
            "Generated: \(ISO8601DateFormatter().string(from: Date()))",
            "App: \(appVersion)",
            "Device: \(deviceSnapshot.modelName)",
            "Installed RAM: \(deviceSnapshot.physicalMemory)",
            "Available storage: \(deviceSnapshot.availableStorage)",
            "Thermal state: \(deviceSnapshot.thermalState)",
            "OS: \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "Session: \(auth.isSignedIn ? "Authenticated" : "Signed out")",
            "Account role: \(account.profile?.role ?? "Unknown")",
            "Backend: \(healthStatus)",
            "Recovery journal: \(recoveryStatus)",
            "Recoverable jobs: \(recoverableJobCount)",
            "History records: \(historyCount)",
            "Photos add permission: \(photosStatus)"
        ]

        let fileManager = FileManager.default
        do {
            let supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("VANTAStudio", isDirectory: true)
            try fileManager.createDirectory(at: supportURL, withIntermediateDirectories: true)
            let probeURL = supportURL.appendingPathComponent(".diagnostic-\(UUID().uuidString)")
            try Data("Vanta Studio".utf8).write(to: probeURL, options: .atomic)
            try fileManager.removeItem(at: probeURL)
            storageStatus = "Passed"
        } catch {
            storageStatus = "Failed"
        }
        lines.append("Application Support write test: \(storageStatus)")
        diagnosticReport = lines.joined(separator: "\n")
        diagnosticSummary = "Diagnostics completed. Review the results above before sharing the report."
    }
}

struct AdminPanelView: View {
    @ObservedObject private var account = BackendAccountStore.shared

    var body: some View {
        Group {
            if account.isLoading && account.profile == nil {
                ProgressView("Verifying administrator access")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !account.isAdmin {
                VStack(spacing: 12) {
                    Image(systemName: "lock.shield").font(.system(size: 32)).foregroundStyle(VANTATheme.amber)
                    Text("Administrator access required").font(.system(size: 17, weight: .semibold))
                    Text("This page is only available to accounts with the admin role verified by the VANTA backend.")
                        .font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary).multilineTextAlignment(.center)
                }
                .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                adminContent
            }
        }
        .background(VANTATheme.background)
        .navigationTitle("Admin Panel")
        .navigationBarTitleDisplayMode(.inline)
        .task { await account.refresh() }
        .refreshable { await account.refresh() }
    }

    private var adminContent: some View {
        List {
            if let stats = account.adminOverview {
                Section("Platform overview · last \(stats.periodDays ?? 30) days") {
                    adminMetric("Total users", value: stats.users.total)
                    adminMetric("New users", value: stats.users.newLast30Days)
                    adminMetric("Active users", value: stats.users.usersWithUsageEventsLast30Days)
                    adminMetric("Active subscriptions", value: stats.subscriptions.active)
                    adminMetric("Usage events", value: stats.usageEvents.total)
                }
                Section("Subscriptions by plan") {
                    ForEach(stats.subscriptions.byPlan.keys.sorted(), id: \.self) { key in
                        adminMetric(key.capitalized, value: stats.subscriptions.byPlan[key] ?? 0)
                    }
                }
                Section("Usage by type") {
                    ForEach(stats.usageEvents.byType.keys.sorted(), id: \.self) { key in
                        adminMetric(key.replacingOccurrences(of: "_", with: " ").capitalized, value: stats.usageEvents.byType[key] ?? 0)
                    }
                }
            } else {
                Section { Text(account.errorMessage ?? "No administrator analytics are available.") }
            }
            Section("Recent audit activity") {
                ForEach(account.auditPage?.items ?? []) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.action).font(.system(size: 12, weight: .semibold)).foregroundStyle(VANTATheme.textPrimary)
                        Text(item.createdAt).font(.system(size: 10, design: .monospaced)).foregroundStyle(VANTATheme.textTertiary)
                        if let target = item.targetUserId {
                            Text("Target: \(target)").font(.system(size: 10)).foregroundStyle(VANTATheme.textSecondary)
                        }
                    }.padding(.vertical, 4)
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func adminMetric(_ title: String, value: Int) -> some View {
        HStack {
            Text(title).foregroundStyle(VANTATheme.textSecondary)
            Spacer()
            Text(value.formatted()).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
        }
    }
}
