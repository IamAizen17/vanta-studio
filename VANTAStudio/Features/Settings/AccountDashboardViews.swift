import SwiftUI

struct ProfileView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @ObservedObject private var auth = AuthSessionStore.shared
    @State private var displayName = ""
    @State private var isSaving = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR VANTA ID")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1.3)
                        .foregroundStyle(VANTATheme.cyan)
                    Text("Profile")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .foregroundStyle(VANTATheme.textPrimary)
                    Text("Manage the account details used by VANTA services.")
                        .font(.system(size: 13))
                        .foregroundStyle(VANTATheme.textSecondary)
                }

                VANTACard {
                    HStack(spacing: 13) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(VANTATheme.cyan)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(account.profile?.displayName ?? "VANTA Member")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(VANTATheme.textPrimary)
                            Text(auth.email ?? account.profile?.email ?? "Signed-in account")
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.textSecondary)
                        }
                        Spacer()
                        Text((account.profile?.role ?? "user").uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(VANTATheme.cyan)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(VANTATheme.cyan.opacity(0.12), in: Capsule())
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("DISPLAY NAME")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(VANTATheme.textTertiary)
                    TextField("Your name", text: $displayName)
                        .textInputAutocapitalization(.words)
                        .padding(14)
                        .background(VANTATheme.surface, in: RoundedRectangle(cornerRadius: 13))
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
                        .frame(minHeight: 46)
                        .foregroundStyle(VANTATheme.background)
                        .background(VANTATheme.cyan, in: RoundedRectangle(cornerRadius: 13))
                    }
                    .buttonStyle(.plain)
                    .disabled(isSaving || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || displayName.count > 80)
                }

                VANTACard {
                    profileRow("Account email", value: auth.email ?? "Unavailable")
                    Divider().overlay(VANTATheme.border)
                    profileRow("Account role", value: account.profile?.role.capitalized ?? "User")
                    Divider().overlay(VANTATheme.border)
                    profileRow("Member since", value: account.profile?.createdAt.map(Self.formattedDate) ?? "Unavailable")
                    Divider().overlay(VANTATheme.border)
                    profileRow("Account ID", value: account.profile?.id ?? auth.userID ?? "Unavailable")
                }

                if let error = account.errorMessage {
                    Text(error).font(.system(size: 12)).foregroundStyle(VANTATheme.amber)
                }
            }
            .padding(VANTATheme.pageInset)
            .frame(maxWidth: 700, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await account.refresh()
            displayName = account.profile?.displayName ?? ""
        }
        .alert("Profile", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func profileRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.system(size: 12, weight: .medium)).foregroundStyle(VANTATheme.textPrimary)
                .multilineTextAlignment(.trailing).textSelection(.enabled)
        }
        .padding(.vertical, 5)
    }

    private static func formattedDate(_ value: String) -> String {
        ISO8601DateFormatter().date(from: value).map {
            DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .none)
        } ?? value
    }
}

struct PremiumView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @ObservedObject private var license = ModelAccessLicenseStore.shared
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
                    Text("Your subscription controls access to Pro AI models. Local compression remains free.")
                        .font(.system(size: 13)).foregroundStyle(VANTATheme.textSecondary)
                }

                VANTACard {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("FREE").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(VANTATheme.textTertiary)
                            Text("₦0").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
                            Text("Local tools and free AI models").font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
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
                        Text("Access to Pro-tier AI models while your subscription is active. Your licence expires no later than the subscription end date.")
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
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("SPECIAL MODELS").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(VANTATheme.cyan)
                                Text("₦1,000").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(VANTATheme.textPrimary)
                                Text("one-time payment").font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "sparkles").font(.system(size: 24)).foregroundStyle(VANTATheme.cyan)
                        }
                        Text("A permanent account entitlement for the Special model pack. It is separate from VANTA Pro.")
                            .font(.system(size: 12)).foregroundStyle(VANTATheme.textSecondary)
                        Label(license.allows(modelID: "isnet_anime_segmentation") ? "Special model access active" : "No Special model entitlement", systemImage: license.allows(modelID: "isnet_anime_segmentation") ? "checkmark.seal.fill" : "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(license.allows(modelID: "isnet_anime_segmentation") ? VANTATheme.teal : VANTATheme.textSecondary)
                        Button { paymentNotice = true } label: {
                            Text("Get Special Models").font(.system(size: 13, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(VANTATheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 13))
                        }.buttonStyle(.plain)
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
                        Label("Administrator access bypasses paid model tiers.", systemImage: "checkmark.shield.fill")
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
            Text("Payment checkout is not connected yet. Your current plan and model entitlements are read directly from the VANTA backend.")
        }
    }
}

struct DeveloperToolsView: View {
    @ObservedObject private var account = BackendAccountStore.shared
    @ObservedObject private var license = ModelAccessLicenseStore.shared
    @State private var healthStatus = "Not checked"

    var body: some View {
        List {
            Section("Backend") {
                LabeledContent("API", value: AuthSessionStore.shared.apiBaseURL?.host ?? "Not configured")
                LabeledContent("Account role", value: account.profile?.role ?? "Unknown")
                LabeledContent("Connection", value: healthStatus)
                Button("Refresh backend status") { Task { await refreshStatus() } }
            }
            Section("AI model licence") {
                LabeledContent("Valid", value: license.isValid ? "Yes" : "No")
                LabeledContent("Expires", value: license.expiresAt.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unavailable")
                if let error = license.errorMessage {
                    Text(error).font(.system(size: 11)).foregroundStyle(VANTATheme.amber)
                }
                Button("Refresh licence") { Task { await license.refresh() } }
            }
            Section("Model processing") {
                LabeledContent("Bundled ONNX Runtime models", value: "\(AIModelProcessingService.shared.availableModelIDs.count)")
                ForEach(AIModelProcessingService.shared.availableModelIDs, id: \.self) { id in
                    Text(id).font(.system(size: 11, design: .monospaced))
                }
            }
            Section("Diagnostics") {
                Button("Refresh account and model catalogue") {
                    Task {
                        await account.refresh()
                        await ModelLibraryStore.shared.refresh()
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(VANTATheme.background)
        .navigationTitle("Developer Tools")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refreshStatus() }
    }

    private func refreshStatus() async {
        await account.refresh()
        await license.refresh()
        guard let base = AuthSessionStore.shared.apiBaseURL,
              let url = URL(string: "/api/v1/health", relativeTo: base) else {
            healthStatus = "Not configured"
            return
        }
        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            healthStatus = (response as? HTTPURLResponse).map { $0.statusCode == 200 ? "Online" : "HTTP \($0.statusCode)" } ?? "Unavailable"
        } catch {
            healthStatus = "Unavailable"
        }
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
