import Foundation

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home
    case task
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .task: return "Task"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house"
        case .task: return "square.stack.3d.up"
        case .settings: return "gearshape"
        }
    }
}
