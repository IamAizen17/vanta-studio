import Foundation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home
    case queue
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .queue: return "Queue"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house"
        case .queue: return "square.stack.3d.up"
        case .settings: return "gearshape"
        }
    }
}
