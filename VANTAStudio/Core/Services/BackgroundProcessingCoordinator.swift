import UIKit

@MainActor
final class BackgroundProcessingCoordinator {
    static let shared = BackgroundProcessingCoordinator()

    private var activeTasks: [UUID: UIBackgroundTaskIdentifier] = [:]

    private init() {}

    func begin(jobID: UUID, onExpiration: @escaping @MainActor () async -> Void) {
        guard activeTasks[jobID] == nil else { return }

        let identifier = UIApplication.shared.beginBackgroundTask(
            withName: "VantaStudio.Encoding.\(jobID.uuidString)",
            expirationHandler: { [weak self] in
                Task { @MainActor in
                    await onExpiration()
                    self?.end(jobID: jobID)
                }
            }
        )

        guard identifier != .invalid else { return }
        activeTasks[jobID] = identifier
    }

    func end(jobID: UUID) {
        guard let identifier = activeTasks.removeValue(forKey: jobID) else { return }
        UIApplication.shared.endBackgroundTask(identifier)
    }

    func endAll() {
        let identifiers = Array(activeTasks.values)
        activeTasks.removeAll()
        for identifier in identifiers {
            UIApplication.shared.endBackgroundTask(identifier)
        }
    }
}
