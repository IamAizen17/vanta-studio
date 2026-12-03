import CoreGraphics
import Foundation
import UIKit

private final class CachedAIFrame: NSObject {
    let image: CGImage

    init(image: CGImage) {
        self.image = image
    }
}

final class AIModelMemoryManager {
    static let shared = AIModelMemoryManager()

    private let cache = NSCache<NSString, CachedAIFrame>()
    private let lock = NSLock()
    private var configuredLimit = 64 * 1024 * 1024
    private var memoryWarningObserver: NSObjectProtocol?
    private var appActiveObserver: NSObjectProtocol?

    var cacheLimitBytes: Int {
        lock.lock()
        defer { lock.unlock() }
        return configuredLimit
    }

    private init() {
        cache.totalCostLimit = configuredLimit
        cache.countLimit = 8
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleMemoryPressure()
        }
        appActiveObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.resetCacheLimit()
        }
    }

    deinit {
        if let memoryWarningObserver {
            NotificationCenter.default.removeObserver(memoryWarningObserver)
        }
        if let appActiveObserver {
            NotificationCenter.default.removeObserver(appActiveObserver)
        }
    }

    func store(_ image: CGImage, forKey key: String) {
        guard !key.isEmpty else { return }
        let (pixels, overflow) = image.width.multipliedReportingOverflow(by: image.height)
        guard !overflow else { return }
        let (bytes, byteOverflow) = pixels.multipliedReportingOverflow(by: 4)
        guard !byteOverflow else { return }
        cache.setObject(CachedAIFrame(image: image), forKey: key as NSString, cost: bytes)
    }

    func image(forKey key: String) -> CGImage? {
        cache.object(forKey: key as NSString)?.image
    }

    func removeImage(forKey key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    func setCacheLimit(bytes: Int) {
        let safeLimit = max(0, bytes)
        lock.lock()
        configuredLimit = safeLimit
        cache.totalCostLimit = safeLimit
        lock.unlock()
    }

    func handleMemoryPressure() {
        cache.removeAllObjects()
        setCacheLimit(bytes: 16 * 1024 * 1024)
        Task { @MainActor in
            AIModelProcessingService.shared.releaseSessionsForMemoryPressure()
            AIModelRuntimeRegistry.shared.releaseSessions()
        }
    }

    func resetCacheLimit() {
        setCacheLimit(bytes: 64 * 1024 * 1024)
    }

    func clear() {
        cache.removeAllObjects()
    }
}
