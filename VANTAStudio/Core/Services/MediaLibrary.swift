import Foundation

extension Notification.Name {
    static let vantaMediaLibraryDidChange = Notification.Name("VANTAMediaLibraryDidChange")
}

enum MediaLibraryError: LocalizedError, Sendable {
    case storageUnavailable
    case sourceUnavailable
    case emptySource
    case insufficientStorage
    case invalidLibraryItem
    case deleteFailed
    case importFailed

    var errorDescription: String? {
        switch self {
        case .storageUnavailable:
            return "VANTA could not access its local media library."
        case .sourceUnavailable:
            return "The selected video is no longer available. Choose it again."
        case .emptySource:
            return "The selected file is empty and cannot be imported."
        case .insufficientStorage:
            return "There is not enough free storage to import this video. Free up space and try again."
        case .invalidLibraryItem:
            return "This item is not a regular file inside the VANTA local library."
        case .deleteFailed:
            return "VANTA could not remove this video from its local library."
        case .importFailed:
            return "The video could not be safely imported into the VANTA library."
        }
    }
}

actor MediaLibrary {
    private let rootURL: URL?
    private let fileManager = FileManager.default

    init(rootURL: URL? = nil) {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        self.rootURL = rootURL ?? applicationSupport?.appendingPathComponent("VANTAStudio/ImportedMedia", isDirectory: true)
    }

    func importFile(
        from sourceURL: URL,
        displayFilename: String? = nil,
        moveSource: Bool = false,
        securityScopeAlreadyAccessed: Bool = false,
        onProgress: (@Sendable (Int64, Int64) -> Void)? = nil
    ) async throws -> ImportedMedia {
        try Task.checkCancellation()

        let didStartAccessing = securityScopeAlreadyAccessed
            ? false
            : sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw MediaLibraryError.sourceUnavailable
        }
        guard let rootURL else {
            throw MediaLibraryError.storageUnavailable
        }

        do {
            try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)

            let sourceFilename = displayFilename ?? sourceURL.lastPathComponent
            let candidateFilename = URL(fileURLWithPath: sourceFilename).lastPathComponent
            let safeFilename = candidateFilename.isEmpty || candidateFilename == "." || candidateFilename == ".."
                ? "Imported Video.mov"
                : candidateFilename
            let destinationURL = uniqueDestination(for: safeFilename, in: rootURL)

            let size: Int64
            if moveSource {
                let sourceAttributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
                size = (sourceAttributes[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 0 else {
                    throw MediaLibraryError.emptySource
                }

                try Task.checkCancellation()
                try fileManager.moveItem(at: sourceURL, to: destinationURL)
                onProgress?(size, size)
            } else {
                let temporaryURL = rootURL
                    .appendingPathComponent(".vanta-import-\(UUID().uuidString).tmp", isDirectory: false)
                defer {
                    try? fileManager.removeItem(at: temporaryURL)
                }

                var coordinationError: NSError?
                var copyError: Error?
                var copiedSize: Int64 = 0

                let coordinator = NSFileCoordinator(filePresenter: nil)
                coordinator.coordinate(
                    readingItemAt: sourceURL,
                    options: [],
                    error: &coordinationError
                ) { coordinatedURL in
                    do {
                        let attributes = try fileManager.attributesOfItem(atPath: coordinatedURL.path)
                        let expectedSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
                        guard expectedSize > 0 else {
                            throw MediaLibraryError.emptySource
                        }
                        try ensureAvailableCapacity(for: expectedSize, in: rootURL)

                        try Self.copyFile(
                            from: coordinatedURL,
                            to: temporaryURL,
                            expectedSize: expectedSize,
                            onProgress: onProgress
                        )
                        copiedSize = expectedSize
                    } catch {
                        copyError = error
                    }
                }

                if let coordinationError {
                    throw coordinationError
                }
                if let copyError {
                    throw copyError
                }
                try Task.checkCancellation()

                let stagedAttributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
                let stagedSize = (stagedAttributes[.size] as? NSNumber)?.int64Value ?? 0
                guard stagedSize > 0, stagedSize == copiedSize else {
                    throw MediaLibraryError.importFailed
                }

                try fileManager.moveItem(at: temporaryURL, to: destinationURL)
                size = stagedSize
            }

            let finalAttributes = try fileManager.attributesOfItem(atPath: destinationURL.path)
            let finalSize = (finalAttributes[.size] as? NSNumber)?.int64Value ?? 0
            guard finalSize > 0, finalSize == size else {
                if !moveSource {
                    try? fileManager.removeItem(at: destinationURL)
                }
                throw MediaLibraryError.importFailed
            }

            let importedMedia = ImportedMedia(
                id: destinationURL.absoluteString,
                url: destinationURL,
                filename: safeFilename,
                fileSize: finalSize,
                importedAt: Date()
            )
            NotificationCenter.default.post(name: .vantaMediaLibraryDidChange, object: nil)
            return importedMedia
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as MediaLibraryError {
            throw error
        } catch let error as CocoaError where error.code == .fileWriteOutOfSpace {
            throw MediaLibraryError.insufficientStorage
        } catch {
            throw MediaLibraryError.importFailed
        }
    }

    private static func copyFile(
        from sourceURL: URL,
        to destinationURL: URL,
        expectedSize: Int64,
        onProgress: (@Sendable (Int64, Int64) -> Void)?
    ) throws {
        guard FileManager.default.createFile(atPath: destinationURL.path, contents: nil) else {
            throw MediaLibraryError.importFailed
        }

        let sourceHandle = try FileHandle(forReadingFrom: sourceURL)
        defer {
            try? sourceHandle.close()
        }
        let destinationHandle = try FileHandle(forWritingTo: destinationURL)
        defer {
            try? destinationHandle.close()
        }

        var copiedSize: Int64 = 0
        while let chunk = try sourceHandle.read(upToCount: 1_048_576), !chunk.isEmpty {
            try Task<Never, Never>.checkCancellation()
            try destinationHandle.write(contentsOf: chunk)
            copiedSize += Int64(chunk.count)
            onProgress?(copiedSize, expectedSize)
        }

        try destinationHandle.synchronize()
        try Task<Never, Never>.checkCancellation()

        guard copiedSize == expectedSize else {
            throw MediaLibraryError.sourceUnavailable
        }
    }

    private func ensureAvailableCapacity(for fileSize: Int64, in directory: URL) throws {
        let (requiredCapacity, overflow) = fileSize.addingReportingOverflow(16 * 1_048_576)
        guard !overflow else {
            throw MediaLibraryError.insufficientStorage
        }

        guard let values = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let availableCapacity = values.volumeAvailableCapacityForImportantUsage else {
            return
        }

        guard availableCapacity >= requiredCapacity else {
            throw MediaLibraryError.insufficientStorage
        }
    }

    private func uniqueDestination(for filename: String, in directory: URL) -> URL {
        let originalURL = directory.appendingPathComponent(filename, isDirectory: false)
        var candidateURL = originalURL
        var suffix = 2

        while fileManager.fileExists(atPath: candidateURL.path) {
            let baseName = originalURL.deletingPathExtension().lastPathComponent
            let fileExtension = originalURL.pathExtension
            let candidateName = fileExtension.isEmpty
                ? "\(baseName) \(suffix)"
                : "\(baseName) \(suffix).\(fileExtension)"
            candidateURL = directory.appendingPathComponent(candidateName, isDirectory: false)
            suffix += 1
        }

        return candidateURL
    }


    func deleteImportedMedia(_ media: ImportedMedia) throws {
        guard let rootURL else {
            throw MediaLibraryError.storageUnavailable
        }

        let libraryPath = rootURL.standardizedFileURL.path
        let targetURL = media.url.standardizedFileURL
        guard targetURL.isFileURL,
              targetURL.deletingLastPathComponent().path == libraryPath,
              !targetURL.lastPathComponent.hasPrefix(".vanta-import-") else {
            throw MediaLibraryError.invalidLibraryItem
        }

        if (try? fileManager.destinationOfSymbolicLink(atPath: targetURL.path)) != nil {
            throw MediaLibraryError.invalidLibraryItem
        }

        do {
            let attributes = try fileManager.attributesOfItem(atPath: targetURL.path)
            guard (attributes[.type] as? FileAttributeType) == .typeRegular else {
                throw MediaLibraryError.invalidLibraryItem
            }
            try fileManager.removeItem(at: targetURL)
            NotificationCenter.default.post(name: .vantaMediaLibraryDidChange, object: nil)
        } catch let error as MediaLibraryError {
            throw error
        } catch {
            throw MediaLibraryError.deleteFailed
        }
    }

    func listImportedMedia() throws -> [ImportedMedia] {
        guard let rootURL else {
            throw MediaLibraryError.storageUnavailable
        }
        guard fileManager.fileExists(atPath: rootURL.path) else {
            return []
        }

        do {
            let urls = try fileManager.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
                options: []
            )

            for temporaryURL in urls where temporaryURL.lastPathComponent.hasPrefix(".vanta-import-") {
                try? fileManager.removeItem(at: temporaryURL)
            }

            return urls.filter {
                !$0.lastPathComponent.hasPrefix(".vanta-import-") && !$0.hasDirectoryPath
            }.compactMap { url in
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey]) else {
                    return nil
                }

                return ImportedMedia(
                    id: url.absoluteString,
                    url: url,
                    filename: url.lastPathComponent,
                    fileSize: Int64(values.fileSize ?? 0),
                    importedAt: values.creationDate ?? .distantPast
                )
            }
            .sorted { $0.importedAt > $1.importedAt }
        } catch {
            throw MediaLibraryError.storageUnavailable
        }
    }
}
