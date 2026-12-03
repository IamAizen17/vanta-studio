import Foundation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home
    case queue
    case aiStudio
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .queue: return "Queue"
        case .aiStudio: return "AI Studio"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house"
        case .queue: return "square.stack.3d.up"
        case .aiStudio: return "sparkles"
        case .settings: return "gearshape"
        }
    }
}
