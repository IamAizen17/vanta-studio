import Foundation

enum MediaLibraryError: LocalizedError, Sendable {
    case storageUnavailable
    case sourceUnavailable
    case emptySource
    case importFailed

    var errorDescription: String? {
        switch self {
        case .storageUnavailable:
            return "VANTA could not access its local media library."
        case .sourceUnavailable:
            return "The selected video is no longer available. Choose it again."
        case .emptySource:
            return "The selected file is empty and cannot be imported."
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

    func importFile(from sourceURL: URL, displayFilename: String? = nil, moveSource: Bool = false) throws -> ImportedMedia {
        let didStartAccessing = sourceURL.startAccessingSecurityScopedResource()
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

        var stagingURL: URL?
        defer {
            if let stagingURL {
                try? fileManager.removeItem(at: stagingURL)
            }
        }

        do {
            try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)

            let sourceAttributes = try fileManager.attributesOfItem(atPath: sourceURL.path)
            let sourceSize = (sourceAttributes[.size] as? NSNumber)?.int64Value ?? 0
            guard sourceSize > 0 else {
                throw MediaLibraryError.emptySource
            }

            let sourceFilename = displayFilename ?? sourceURL.lastPathComponent
            let candidateFilename = URL(fileURLWithPath: sourceFilename).lastPathComponent
            let safeFilename = candidateFilename.isEmpty || candidateFilename == "." || candidateFilename == ".."
                ? "Imported Video.mov"
                : candidateFilename
            let destinationURL = uniqueDestination(for: safeFilename, in: rootURL)
            let temporaryURL = rootURL.appendingPathComponent(".vanta-import-\(UUID().uuidString).tmp", isDirectory: false)
            stagingURL = temporaryURL

            if moveSource {
                try fileManager.moveItem(at: sourceURL, to: temporaryURL)
            } else {
                try fileManager.copyItem(at: sourceURL, to: temporaryURL)
            }

            let attributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            guard size > 0 else {
                throw MediaLibraryError.emptySource
            }

            try fileManager.moveItem(at: temporaryURL, to: destinationURL)
            stagingURL = nil

            return ImportedMedia(
                id: destinationURL.absoluteString,
                url: destinationURL,
                filename: safeFilename,
                fileSize: size,
                importedAt: Date()
            )
        } catch let error as MediaLibraryError {
            throw error
        } catch {
            throw MediaLibraryError.importFailed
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
