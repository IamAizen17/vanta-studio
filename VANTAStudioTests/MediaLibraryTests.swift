import XCTest
@testable import VANTAStudio

final class MediaLibraryTests: XCTestCase {
    func testSupportedMediaFileAcceptsDeclaredVideoTypes() {
        let extensions = ["mp4", "mov", "m4v", "avi", "mkv", "mpg", "mpeg"]

        for fileExtension in extensions {
            let url = URL(fileURLWithPath: "/tmp/clip.\(fileExtension)")
            XCTAssertTrue(
                SupportedMediaFile.isVideoFile(url),
                "Expected .\(fileExtension) to be accepted."
            )
        }
    }

    func testSupportedMediaFileRejectsNonVideoAndRemoteURLs() {
        let documentURL = URL(fileURLWithPath: "/tmp/document.pdf")
        let remoteURL = URL(string: "https://example.com/clip.mp4")!

        XCTAssertFalse(SupportedMediaFile.isVideoFile(documentURL))
        XCTAssertFalse(SupportedMediaFile.isVideoFile(remoteURL))
    }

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

    func testCancelledCopyPreservesSourceAndRemovesPartialImport() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("large-source.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data(repeating: 0x5A, count: 4 * 1_048_576).write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let importTask = Task {
            try await library.importFile(from: sourceURL, onProgress: { _, _ in
                withUnsafeCurrentTask { task in
                    task?.cancel()
                }
            })
        }

        do {
            _ = try await importTask.value
            XCTFail("A cancelled import must not complete.")
        } catch is CancellationError {
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
        let imported = try await library.listImportedMedia()
        XCTAssertTrue(imported.isEmpty)

        let remainingFiles = try FileManager.default.contentsOfDirectory(
            at: libraryRoot,
            includingPropertiesForKeys: nil
        )
        XCTAssertTrue(remainingFiles.isEmpty)
    }

    func testLargeFileCopyPreservesExactContents() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("large-source.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)
        let contents = Data((0..<(3 * 1_048_576)).map { UInt8($0 % 251) })

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try contents.write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let imported = try await library.importFile(from: sourceURL)

        XCTAssertEqual(imported.fileSize, Int64(contents.count))
        XCTAssertEqual(try Data(contentsOf: imported.url), contents)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
    }

    func testDeleteRemovesLibraryCopyAndPreservesOriginal() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let sourceURL = testRoot.appendingPathComponent("source.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("original-video".utf8).write(to: sourceURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let imported = try await library.importFile(from: sourceURL)
        try await library.deleteImportedMedia(imported)

        XCTAssertTrue(FileManager.default.fileExists(atPath: sourceURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: imported.url.path))
        let remainingMedia = try await library.listImportedMedia()
        XCTAssertTrue(remainingMedia.isEmpty)
    }

    func testDeleteRejectsFilesOutsideLibrary() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let externalURL = testRoot.appendingPathComponent("external.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)

        try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
        try Data("do-not-delete".utf8).write(to: externalURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let externalMedia = ImportedMedia(
            id: externalURL.absoluteString,
            url: externalURL,
            filename: externalURL.lastPathComponent,
            fileSize: 13,
            importedAt: Date()
        )

        do {
            try await library.deleteImportedMedia(externalMedia)
            XCTFail("The library must not delete files outside its root.")
        } catch let error as MediaLibraryError {
            guard case .invalidLibraryItem = error else {
                return XCTFail("Unexpected deletion error: \(error)")
            }
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: externalURL.path))
    }

    func testDeleteRejectsSymbolicLinksInsideLibrary() async throws {
        let testRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("VANTA-MediaLibraryTests-\(UUID().uuidString)", isDirectory: true)
        let externalURL = testRoot.appendingPathComponent("external.mov")
        let libraryRoot = testRoot.appendingPathComponent("library", isDirectory: true)
        let linkURL = libraryRoot.appendingPathComponent("linked.mov")

        try FileManager.default.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        try Data("do-not-delete".utf8).write(to: externalURL)
        try FileManager.default.createSymbolicLink(at: linkURL, withDestinationURL: externalURL)
        defer { try? FileManager.default.removeItem(at: testRoot) }

        let library = MediaLibrary(rootURL: libraryRoot)
        let linkedMedia = ImportedMedia(
            id: linkURL.absoluteString,
            url: linkURL,
            filename: linkURL.lastPathComponent,
            fileSize: 13,
            importedAt: Date()
        )

        do {
            try await library.deleteImportedMedia(linkedMedia)
            XCTFail("The library must not delete symbolic links.")
        } catch let error as MediaLibraryError {
            guard case .invalidLibraryItem = error else {
                return XCTFail("Unexpected deletion error: \(error)")
            }
        }

        XCTAssertTrue(FileManager.default.fileExists(atPath: externalURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: linkURL.path))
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
