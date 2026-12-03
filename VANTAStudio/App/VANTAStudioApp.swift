import SwiftUI

@main
struct VANTAStudioApp: App {

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .task {
                    await AuthSessionStore.shared.refreshSessionState()
                }
        }
    }
}
