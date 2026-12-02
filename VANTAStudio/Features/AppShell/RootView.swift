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
    @StateObject private var importModel = MediaImportViewModel()
    @State private var selectedTab: AppTab = .home
    @State private var sidebarSelection: AppTab? = .home
    @State private var navigationDepth = 0
    @State private var navigationResetID = UUID()

    var body: some View {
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
                    .navigationTitle("VANTA STUDIO")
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
                }
            } else {
                VStack(spacing: 0) {
                    NavigationStack {
                        destination(for: selectedTab)
                    }
                    .id(navigationResetID)
                    .onPreferenceChange(RootNavigationDepthKey.self) { depth in
                        withAnimation(.easeInOut(duration: 0.18)) {
                            navigationDepth = depth
                        }
                    }

                    if navigationDepth == 0 {
                        BottomNavigationBar(selection: $selectedTab)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .background(VANTATheme.background)
            }
        }
        .tint(VANTATheme.cyan)
        .onOpenURL { url in
            selectTab(.home)
            navigationResetID = UUID()
            importModel.importExternalFile(url)
        }
    }

    private func selectTab(_ tab: AppTab) {
        selectedTab = tab
        sidebarSelection = tab
        navigationDepth = 0
    }

    @ViewBuilder
    private func destination(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeView(onSelectTab: selectTab, importModel: importModel)
        case .queue:
            QueueView()
        case .aiStudio:
            AIStudioView()
        case .settings:
            SettingsView()
        }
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
