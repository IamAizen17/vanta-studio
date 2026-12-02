import Foundation

struct NOVAExportRecord: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let sourceFilename: String
    let outputFilename: String
    var outputFilePath: String?
    let sourceBytes: Int64
    let outputBytes: Int64
    let createdAt: Date
    let profile: String
    let resolution: String
    var photosAssetLocalIdentifier: String?
    var photosSaveError: String?

    var outputURL: URL? {
        guard let outputFilePath else { return nil }
        return URL(fileURLWithPath: outputFilePath)
    }

    var isSavedToPhotos: Bool {
        photosAssetLocalIdentifier != nil
    }
}

enum NOVAExportHistoryError: LocalizedError, Equatable, Sendable {
    case unavailable
    case invalidExport

    var errorDescription: String? {
        switch self {
        case .unavailable: return "VANTA could not access export history."
        case .invalidExport: return "This export is not stored in the VANTA exports folder."
        }
    }
}

actor NOVAExportHistoryStore {
    static let shared = NOVAExportHistoryStore()

    private let fileManager = FileManager.default
    private let historyURL: URL?
    private let exportDirectory: URL?

    init(historyURL: URL? = nil, exportDirectory: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("VANTAStudio", isDirectory: true)
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("NOVA Exports", isDirectory: true)
        self.historyURL = historyURL ?? support?.appendingPathComponent("ExportHistory.json")
        self.exportDirectory = exportDirectory ?? documents
    }

    func records() throws -> [NOVAExportRecord] {
        guard let historyURL else { throw NOVAExportHistoryError.unavailable }
        guard fileManager.fileExists(atPath: historyURL.path) else { return [] }
        do {
            let data = try Data(contentsOf: historyURL)
            return try JSONDecoder().decode([NOVAExportRecord].self, from: data)
                .sorted { $0.createdAt > $1.createdAt }
        } catch {
            throw NOVAExportHistoryError.unavailable
        }
    }

    func clearHistory() throws {
        try persist([])
    }

    func add(_ record: NOVAExportRecord) throws {
        var current = try records()
        current.removeAll { $0.id == record.id }
        current.insert(record, at: 0)
        try persist(current)
    }

    func updatePhotosStatus(id: String, assetIdentifier: String?, errorMessage: String?) throws {
        var current = try records()
        guard let index = current.firstIndex(where: { $0.id == id }) else { return }
        current[index].photosAssetLocalIdentifier = assetIdentifier
        current[index].photosSaveError = errorMessage
        try persist(current)
    }

    func removeLocalExport(id: String) throws {
        var current = try records()
        guard let index = current.firstIndex(where: { $0.id == id }) else { return }
        if let path = current[index].outputFilePath {
            try removeExportFile(at: URL(fileURLWithPath: path))
        }
        current[index].outputFilePath = nil
        try persist(current)
    }

    func removePhotosReference(id: String) throws {
        var current = try records()
        guard let index = current.firstIndex(where: { $0.id == id }) else { return }
        current[index].photosAssetLocalIdentifier = nil
        current[index].photosSaveError = nil
        try persist(current)
    }

    private func removeExportFile(at url: URL) throws {
        guard let exportDirectory else { throw NOVAExportHistoryError.unavailable }
        let root = exportDirectory.standardizedFileURL
        let target = url.standardizedFileURL
        guard target.isFileURL,
              target.deletingLastPathComponent() == root,
              !target.lastPathComponent.hasPrefix("."),
              (try? fileManager.destinationOfSymbolicLink(atPath: target.path)) == nil else {
            throw NOVAExportHistoryError.invalidExport
        }
        if fileManager.fileExists(atPath: target.path) {
            let attributes = try fileManager.attributesOfItem(atPath: target.path)
            guard (attributes[.type] as? FileAttributeType) == .typeRegular else {
                throw NOVAExportHistoryError.invalidExport
            }
            try fileManager.removeItem(at: target)
        }
    }

    private func persist(_ records: [NOVAExportRecord]) throws {
        guard let historyURL else { throw NOVAExportHistoryError.unavailable }
        do {
            try fileManager.createDirectory(
                at: historyURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(records).write(to: historyURL, options: .atomic)
        } catch {
            throw NOVAExportHistoryError.unavailable
        }
    }
}
