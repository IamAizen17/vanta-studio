import XCTest
@testable import VANTAStudio

final class MediaLibraryTests: XCTestCase {
    func testImportCopiesSourceAndPreservesOriginal() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("source.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)
        let contents = Data("test-video-payload".utf8)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try contents.write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let imported = try await library.importFile(from: sourceURL)

        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: imported.url.path))
        XCTAssertNotEqual(sourceURL, imported.url)
        XCTAssertEqual(try Data(contentsOf: imported.url), contents)
        XCTAssertEqual(imported.fileSize, Int64(contents.count))
    }

    func testEmptyFileIsRejectedAndNotListed() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("empty.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data().write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)

        do {
            _ = try await library.importFile(from: sourceURL)
            XCTFail("An empty file must not be imported.")
        } catch let error as MediaLibraryError {
            guard case .emptySource = error else {
                return XCTFail("Unexpected media import error: \(error)")
            }
        }

        let listed = try await library.listImportedMedia()
        XCTAssertTrue(listed.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
    }

    func testEmptyStagedMovePreservesSourceFile() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("empty.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data().write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)

        do {
            _ = try await library.importFile(from: sourceURL, moveSource: true)
            XCTFail("An empty staged source must not be moved.")
        } catch let error as MediaLibraryError {
            guard case .emptySource = error else {
                return XCTFail("Unexpected media import error: \(error)")
            }
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
        let importedMedia = try await library.listImportedMedia()
        XCTAssertTrue(importedMedia.isEmpty)
    }

    func testDisplayFilenameCannotEscapeLibraryDirectory() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("source.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("video".utf8).write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let imported = try await library.importFile(
            from: sourceURL,
            displayFilename: "../../outside.mov"
        )

        XCTAssertEqual(imported.filename, "outside.mov")
        XCTAssertEqual(imported.url.deletingLastPathComponent(), libraryRoot)
    }

    func testRepeatedImportsUseDistinctDestinations() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("clip.mp4")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("video".utf8).write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let first = try await library.importFile(from: sourceURL)
        let second = try await library.importFile(from: sourceURL)

        XCTAssertNotEqual(first.url, second.url)
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.url.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.url.path))
    }

    func testMoveStagedImportMovesFileIntoLibrary() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let stagedURL = testRoot.appendingPathComponent("staged.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("video".utf8).write(to: stagedURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let imported = try await library.importFile(
            from: stagedURL,
            displayFilename: "Photo Library Video.mov",
            moveSource: true
        )

        XCTAssertFalse(FileManager.default.fileExists(atPath: stagedURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: imported.url.path))
        XCTAssertEqual(imported.filename, "Photo Library Video.mov")
    }

    func testLibraryListsImportedMedia() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("clip.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("video".utf8).write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        _ = try await library.importFile(from: sourceURL)
        let listed = try await library.listImportedMedia()

        XCTAssertEqual(listed.count, 1)
        XCTAssertEqual(listed.first?.filename, "clip.mov")
    }
}
