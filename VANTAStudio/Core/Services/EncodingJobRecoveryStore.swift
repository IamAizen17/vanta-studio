import Foundation

enum EncodingRecoveryState: String, Codable, Sendable {
    case running
    case interrupted
    case completed
    case failed
    case cancelled
}

struct EncodingRecoveryRecord: Codable, Identifiable, Sendable {
    let id: UUID
    let request: EncodingRequest
    var state: EncodingRecoveryState
    var updatedAt: Date
    var lastError: String?
    var photosAssetLocalIdentifier: String? = nil
}

enum EncodingRecoveryStoreError: LocalizedError {
    case activeJobCannotBeRemoved

    var errorDescription: String? {
        switch self {
        case .activeJobCannotBeRemoved:
            return "An active encoding job cannot be removed from recovery."
        }
    }
}

actor EncodingJobRecoveryStore {
    static let shared = EncodingJobRecoveryStore()

    private let fileManager = FileManager.default
    private let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.fileURL = support.appendingPathComponent("EncodingJobs.json")
        }
    }

    func save(_ request: EncodingRequest) throws {
        var records = try load()
        records.removeAll { $0.id == request.jobID }
        records.insert(
            EncodingRecoveryRecord(
                id: request.jobID,
                request: request,
                state: .running,
                updatedAt: Date(),
                lastError: nil
            ),
            at: 0
        )
        try persist(records)
    }

    func update(
        jobID: UUID,
        state: EncodingRecoveryState,
        error: String? = nil
    ) throws {
        var records = try load()
        guard let index = records.firstIndex(where: { $0.id == jobID }) else { return }
        records[index].state = state
        records[index].updatedAt = Date()
        records[index].lastError = error
        try persist(records)
    }

    func updatePhotosAsset(jobID: UUID, identifier: String?, error: String? = nil) throws {
        var records = try load()
        guard let index = records.firstIndex(where: { $0.id == jobID }) else { return }
        records[index].photosAssetLocalIdentifier = identifier
        records[index].lastError = error
        records[index].updatedAt = Date()
        try persist(records)
    }

    func markInterruptedJobs() throws -> [EncodingRecoveryRecord] {
        var records = try load()
        for index in records.indices where records[index].state == .running {
            records[index].state = .interrupted
            records[index].updatedAt = Date()
            records[index].lastError = "The app stopped before the encoding job completed."
        }
        try persist(records)
        return records.filter { $0.state == .interrupted }
    }

    func recoverableJobs() throws -> [EncodingRecoveryRecord] {
        try load().filter {
            $0.state == .interrupted || $0.state == .failed || $0.state == .completed
        }
    }

    func remove(jobID: UUID) throws {
        var records = try load()
        guard let index = records.firstIndex(where: { $0.id == jobID }) else { return }
        guard records[index].state != .running else {
            throw EncodingRecoveryStoreError.activeJobCannotBeRemoved
        }
        records.remove(at: index)
        try persist(records)
    }

    @discardableResult
    func clearRecoverableJobs() throws -> Int {
        var records = try load()
        let originalCount = records.count
        records.removeAll {
            $0.state == .interrupted || $0.state == .failed || $0.state == .completed
        }
        let removedCount = originalCount - records.count
        if removedCount > 0 {
            try persist(records)
        }
        return removedCount
    }

    private func load() throws -> [EncodingRecoveryRecord] {
        guard fileManager.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([EncodingRecoveryRecord].self, from: data)
    }

    private func persist(_ records: [EncodingRecoveryRecord]) throws {
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(records).write(to: fileURL, options: .atomic)
    }
}

enum LocalEncodingWorkerError: LocalizedError {
    case unsupportedEngine(String)
    case workerBusy

    var errorDescription: String? {
        switch self {
        case .unsupportedEngine(let identifier):
            return "The saved job references an unsupported encoding engine: \(identifier)."
        case .workerBusy:
            return "Another local encoding job is already running."
        }
    }
}

actor LocalEncodingWorker {
    static let shared = LocalEncodingWorker()

    private let novaEngine = NOVAEngine()
    private let ffmpegEngine = FFmpegEngine()
    private let recoveryStore = EncodingJobRecoveryStore.shared
    private var backgroundInterruptedJobIDs = Set<UUID>()
    private var cancelledJobIDs = Set<UUID>()
    private var activeJobID: UUID?

    func capabilities() async throws -> EngineCapabilities {
        try await novaEngine.capabilities()
    }

    func run(
        _ request: EncodingRequest,
        onEvent: @escaping @Sendable (EncodingEvent) -> Void
    ) async throws -> EncodingOutput {
        guard activeJobID == nil else {
            throw LocalEncodingWorkerError.workerBusy
        }
        activeJobID = request.jobID
        defer {
            if activeJobID == request.jobID {
                activeJobID = nil
            }
        }

        do {
            try await recoveryStore.save(request)
            if backgroundInterruptedJobIDs.contains(request.jobID) || cancelledJobIDs.contains(request.jobID) {
                throw CancellationError()
            }
            let output: EncodingOutput
            switch request.engineIdentifier {
            case "ffmpeg":
                await ffmpegEngine.prepare(jobID: request.jobID)
                if backgroundInterruptedJobIDs.contains(request.jobID) || cancelledJobIDs.contains(request.jobID) {
                    await ffmpegEngine.discardPreparation(jobID: request.jobID)
                    throw CancellationError()
                }
                output = try await ffmpegEngine.encode(request, onEvent: onEvent)
            case "nova":
                await novaEngine.prepare(jobID: request.jobID)
                if backgroundInterruptedJobIDs.contains(request.jobID) || cancelledJobIDs.contains(request.jobID) {
                    await novaEngine.discardPreparation(jobID: request.jobID)
                    throw CancellationError()
                }
                output = try await novaEngine.encode(request, onEvent: onEvent)
            default:
                throw LocalEncodingWorkerError.unsupportedEngine(request.engineIdentifier)
            }
            try await recoveryStore.update(jobID: request.jobID, state: .completed)
            backgroundInterruptedJobIDs.remove(request.jobID)
            cancelledJobIDs.remove(request.jobID)
            return output
        } catch is CancellationError {
            if backgroundInterruptedJobIDs.remove(request.jobID) != nil {
                try? await recoveryStore.update(
                    jobID: request.jobID,
                    state: .interrupted,
                    error: "iOS ended the background execution window. Retry this job from Queue."
                )
            } else {
                cancelledJobIDs.remove(request.jobID)
                try? await recoveryStore.update(jobID: request.jobID, state: .cancelled)
            }
            throw CancellationError()
        } catch {
            backgroundInterruptedJobIDs.remove(request.jobID)
            cancelledJobIDs.remove(request.jobID)
            try? await recoveryStore.update(
                jobID: request.jobID,
                state: .failed,
                error: error.localizedDescription
            )
            throw error
        }
    }

    func cancel(
        jobID: UUID,
        engineIdentifier: String = "nova",
        preserveForRecovery: Bool = false
    ) async {
        guard activeJobID == jobID,
              engineIdentifier == "ffmpeg" || engineIdentifier == "nova" else { return }
        if preserveForRecovery {
            backgroundInterruptedJobIDs.insert(jobID)
        } else {
            cancelledJobIDs.insert(jobID)
        }
        switch engineIdentifier {
        case "ffmpeg":
            await ffmpegEngine.cancel(jobID: jobID)
        case "nova":
            await novaEngine.cancel(jobID: jobID)
        default:
            return
        }
    }

    func recoverableJobs() async -> [EncodingRecoveryRecord] {
        (try? await recoveryStore.recoverableJobs()) ?? []
    }
}
