import SwiftUI

struct RootNavigationDepthKey: PreferenceKey {
    static let defaultValue = 0

    static func reduce(value: inout Int, nextValue: () -> Int) {
        value = max(value, nextValue())
    }
}

struct RootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var importModel = MediaImportViewModel()
    @State private var selectedTab: AppTab = .home
    @State private var sidebarSelection: AppTab? = .home
    @State private var navigationDepth = 0
    @State private var navigationResetID = UUID()
    @AppStorage("vanta.didCompleteWelcome") private var hasCompletedWelcome = false

    var body: some View {
        Group {
            if hasCompletedWelcome {
                mainInterface
                    .transition(reduceMotion ? .identity : .opacity)
            } else {
                WelcomeFlowView {
                    withAnimation(reduceMotion ? nil : VANTATheme.motionOnboarding) {
                        hasCompletedWelcome = true
                    }
                    navigationResetID = UUID()
                }
                .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .tint(VANTATheme.cyan)
        .onOpenURL { url in
            if url.scheme == AuthSessionStore.callbackURL.scheme {
                Task { await AuthSessionStore.shared.handleRedirect(url) }
                return
            }
            selectTab(.home)
            navigationResetID = UUID()
            importModel.importExternalFile(url)
        }
        .task {
            _ = try? await EncodingJobRecoveryStore.shared.markInterruptedJobs()
            await AuthSessionStore.shared.refreshSessionState()
            await BackendAccountStore.shared.refresh()
        }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            Task {
                await AuthSessionStore.shared.refreshSessionState()
                await BackendAccountStore.shared.refresh()
            }
        }
    }

    private var mainInterface: some View {
        Group {
            if horizontalSizeClass == .regular && verticalSizeClass == .regular {
                NavigationSplitView {
                    List(selection: $sidebarSelection) {
                        Section("Workspace") {
                            ForEach(AppTab.allCases) { tab in
                                Label(tab.title, systemImage: tab.symbol)
                                    .tag(tab as AppTab?)
                            }
                        }
                    }
                    .listStyle(.sidebar)
                    .navigationTitle("Vanta Studio")
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            VANTABrandWordmark()
                        }
                    }
                    .onChange(of: sidebarSelection) { tab in
                        if let tab {
                            selectTab(tab)
                        }
                    }
                } detail: {
                    NavigationStack {
                        destination(for: selectedTab)
                    }
                    .id(navigationResetID)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink {
                                ProfileView()
                            } label: {
                                ProfileAvatarIcon()
                            }
                            .accessibilityLabel("Profile and account")
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink {
                                ProfileView()
                            } label: {
                                ProfileAvatarIcon()
                            }
                            .accessibilityLabel("Profile and account")
                        }
                    }
                }
            } else {
                VStack(spacing: 0) {
                    NavigationStack {
                        destination(for: selectedTab)
                    }
                    .id(navigationResetID)
                    .onPreferenceChange(RootNavigationDepthKey.self) { depth in
                        withAnimation(reduceMotion ? nil : VANTATheme.motionDock) {
                            navigationDepth = depth
                        }
                    }

                    if navigationDepth == 0 {
                        BottomNavigationBar(selection: $selectedTab)
                            .transition(reduceMotion ? .identity : .asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .offset(y: 20).combined(with: .opacity)
                            ))
                    }
                }
                .background(VANTATheme.background)
            }
        }
        .animation(reduceMotion ? nil : VANTATheme.motionNavigation, value: selectedTab)
    }

    private func selectTab(_ tab: AppTab) {
        withAnimation(reduceMotion ? nil : VANTATheme.motionNavigation) {
            selectedTab = tab
            sidebarSelection = tab
            navigationDepth = 0
        }
    }

    @ViewBuilder
    private func destination(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeView(importModel: importModel)
        case .queue:
            QueueView()
        case .settings:
            SettingsView()
        }
    }
}

private struct ProfileAvatarIcon: View {
    @ObservedObject private var auth = AuthSessionStore.shared
    @ObservedObject private var account = BackendAccountStore.shared

    var body: some View {
        Group {
            if auth.isSignedIn,
               let rawURL = account.profile?.avatarURL,
               let url = URL(string: rawURL),
               url.scheme == "https" {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(Circle())
        .overlay(Circle().stroke(VANTATheme.border, lineWidth: 1))
    }

    private var fallback: some View {
        Image(systemName: auth.isSignedIn ? "person.crop.circle.fill" : "person.crop.circle")
            .font(.system(size: 27, weight: .regular))
            .foregroundStyle(VANTATheme.cyan)
            .frame(width: 32, height: 32)
    }
}

private struct BottomNavigationBar: View {
    @Binding var selection: AppTab
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: verticalSizeClass == .compact ? 16 : 18, weight: selection == tab ? .semibold : .regular))
                        Text(tab.title)
                            .font(.system(size: verticalSizeClass == .compact ? 9 : 10, weight: selection == tab ? .semibold : .medium))
                    }
                    .foregroundStyle(selection == tab ? VANTATheme.cyan : VANTATheme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .frame(height: verticalSizeClass == .compact ? 44 : 58)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, verticalSizeClass == .compact ? 3 : 7)
        .background(VANTATheme.backgroundSecondary)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(VANTATheme.border)
                .frame(height: 1)
        }
    }
}
