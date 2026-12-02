import XCTest
@testable import VANTAStudio

final class NOVAExportHistoryStoreTests: XCTestCase {
    func testHistoryPersistsCompletedExportAcrossStoreInstances() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-History-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let exports = root.appendingPathComponent("NOVA Exports", isDirectory: true)
        let historyURL = root.appendingPathComponent("ExportHistory.json")
        try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)

        let outputURL = exports.appendingPathComponent("result.mp4")
        XCTAssertTrue(FileManager.default.createFile(atPath: outputURL.path, contents: Data([1, 2, 3])))

        let record = NOVAExportRecord(
            id: UUID().uuidString,
            sourceFilename: "source.mov",
            outputFilename: outputURL.lastPathComponent,
            outputFilePath: outputURL.path,
            sourceBytes: 1_000,
            outputBytes: 500,
            createdAt: Date(),
            profile: "Quality First",
            resolution: "Original",
            photosAssetLocalIdentifier: nil,
            photosSaveError: nil
        )

        let firstStore = NOVAExportHistoryStore(historyURL: historyURL, exportDirectory: exports)
        try await firstStore.add(record)

        let secondStore = NOVAExportHistoryStore(historyURL: historyURL, exportDirectory: exports)
        let records = try await secondStore.records()

        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.id, record.id)
        XCTAssertEqual(records.first?.outputURL, outputURL)
    }

    func testDeletingLocalExportKeepsHistoryRecord() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-History-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let exports = root.appendingPathComponent("NOVA Exports", isDirectory: true)
        let historyURL = root.appendingPathComponent("ExportHistory.json")
        try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)

        let outputURL = exports.appendingPathComponent("result.mp4")
        XCTAssertTrue(FileManager.default.createFile(atPath: outputURL.path, contents: Data([1, 2, 3])))

        let record = NOVAExportRecord(
            id: UUID().uuidString,
            sourceFilename: "source.mov",
            outputFilename: outputURL.lastPathComponent,
            outputFilePath: outputURL.path,
            sourceBytes: 1_000,
            outputBytes: 500,
            createdAt: Date(),
            profile: "Quality First",
            resolution: "Original",
            photosAssetLocalIdentifier: nil,
            photosSaveError: nil
        )

        let store = NOVAExportHistoryStore(historyURL: historyURL, exportDirectory: exports)
        try await store.add(record)
        try await store.removeLocalExport(id: record.id)

        let records = try await store.records()
        XCTAssertFalse(FileManager.default.fileExists(atPath: outputURL.path))
        XCTAssertEqual(records.count, 1)
        XCTAssertNil(records.first?.outputURL)
    }

    func testExportDeletionRejectsPathsOutsideManagedDirectory() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-History-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let exports = root.appendingPathComponent("NOVA Exports", isDirectory: true)
        let historyURL = root.appendingPathComponent("ExportHistory.json")
        let outsideURL = root.appendingPathComponent("keep-me.mp4")
        try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)
        XCTAssertTrue(FileManager.default.createFile(atPath: outsideURL.path, contents: Data([1, 2, 3])))

        let record = NOVAExportRecord(
            id: UUID().uuidString,
            sourceFilename: "source.mov",
            outputFilename: outsideURL.lastPathComponent,
            outputFilePath: outsideURL.path,
            sourceBytes: 1_000,
            outputBytes: 500,
            createdAt: Date(),
            profile: "Quality First",
            resolution: "Original",
            photosAssetLocalIdentifier: nil,
            photosSaveError: nil
        )

        let store = NOVAExportHistoryStore(historyURL: historyURL, exportDirectory: exports)
        try await store.add(record)

        do {
            try await store.removeLocalExport(id: record.id)
            XCTFail("Expected external path deletion to be rejected")
        } catch let error as NOVAExportHistoryError {
            XCTAssertEqual(error, .invalidExport)
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: outsideURL.path))
    }
    func testClearingHistoryPreservesExportFiles() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-History-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let exports = root.appendingPathComponent("NOVA Exports", isDirectory: true)
        let historyURL = root.appendingPathComponent("ExportHistory.json")
        try FileManager.default.createDirectory(at: exports, withIntermediateDirectories: true)

        let outputURL = exports.appendingPathComponent("preserved-export.mp4")
        XCTAssertTrue(FileManager.default.createFile(atPath: outputURL.path, contents: Data([1, 2, 3])))

        let record = NOVAExportRecord(
            id: UUID().uuidString,
            sourceFilename: "source.mov",
            outputFilename: outputURL.lastPathComponent,
            outputFilePath: outputURL.path,
            sourceBytes: 1_000,
            outputBytes: 500,
            createdAt: Date(),
            profile: "Standard",
            resolution: "Original",
            photosAssetLocalIdentifier: nil,
            photosSaveError: nil
        )

        let store = NOVAExportHistoryStore(historyURL: historyURL, exportDirectory: exports)
        try await store.add(record)
        try await store.clearHistory()

        let clearedRecords = try await store.records()
        XCTAssertTrue(clearedRecords.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: outputURL.path))
    }

}
