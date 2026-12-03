import CoreGraphics
import Foundation

actor AIInferenceGate {
    private var availablePermits = 1
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        if availablePermits > 0 {
            availablePermits -= 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func release() {
        if waiters.isEmpty {
            availablePermits += 1
        } else {
            waiters.removeFirst().resume()
        }
    }
}

final class AIFramePipeline {
    static let shared = AIFramePipeline()

    private let gate = AIInferenceGate()
    private let memory = AIModelMemoryManager.shared

    private init() {}

    func process(
        frames: [CGImage],
        cacheKey: String? = nil,
        using session: any AIModelInferenceSession
    ) async throws -> CGImage {
        guard !frames.isEmpty else {
            throw AIModelRuntimeError.missingInputImages
        }
        return try await process(cacheKey: cacheKey) {
            try await session.predict(images: frames)
        }
    }

    func process(
        cacheKey: String? = nil,
        operation: () async throws -> CGImage
    ) async throws -> CGImage {
        if let cacheKey, let cached = memory.image(forKey: cacheKey) {
            return cached
        }

        await gate.acquire()
        do {
            let output = try await operation()
            if let cacheKey {
                memory.store(output, forKey: cacheKey)
            }
            await gate.release()
            return output
        } catch {
            await gate.release()
            throw error
        }
    }
}
