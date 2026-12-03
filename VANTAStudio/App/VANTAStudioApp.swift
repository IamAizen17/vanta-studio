import SwiftUI

@main
struct VANTAStudioApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .task {
                    await AuthSessionStore.shared.refreshSessionState()
                    if AuthSessionStore.shared.isSignedIn {
                        await ModelAccessLicenseStore.shared.refresh()
                    }
                }
                .onChange(of: scenePhase) { phase in
                    guard phase == .active, AuthSessionStore.shared.isSignedIn else { return }
                    Task {
                        await ModelAccessLicenseStore.shared.refresh()
                    }
                }
        }
    }
}
