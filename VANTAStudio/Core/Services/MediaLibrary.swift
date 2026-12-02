import Foundation

enum MediaLibraryError: LocalizedError {
    case storageUnavailable
    case sourceUnavailable
    case importFailed

    var errorDescription: String? {
        switch self {
        case .storageUnavailable:
            return "VANTA could not access its local media library."
        case .sourceUnavailable:
            return "The selected video is no longer available. Choose it again."
        case .importFailed:
            return "The video could not be copied into the VANTA library."
        }
    }
}

actor MediaLibrary {
    private let rootURL: URL
    private let fileManager: FileManager

    init(rootURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let applicationSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        self.rootURL = rootURL ?? applicationSupport.appendingPathComponent("VANTAStudio/ImportedMedia", isDirectory: true)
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

        do {
            try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)

            let sourceFilename = displayFilename ?? sourceURL.lastPathComponent
            let safeFilename = sourceFilename.isEmpty ? "Imported Video.mov" : URL(fileURLWithPath: sourceFilename).lastPathComponent
            let uniquePrefix = String(UUID().uuidString.prefix(8))
            let destinationURL = rootURL.appendingPathComponent("\(uniquePrefix)-\(safeFilename)", isDirectory: false)

            if moveSource {
                try fileManager.moveItem(at: sourceURL, to: destinationURL)
            } else {
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
            }

            let attributes = try fileManager.attributesOfItem(atPath: destinationURL.path)
            let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0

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

    func listImportedMedia() throws -> [ImportedMedia] {
        guard fileManager.fileExists(atPath: rootURL.path) else {
            return []
        }

        do {
            let urls = try fileManager.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )

            return urls.compactMap { url in
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) else {
                    return nil
                }

                return ImportedMedia(
                    id: url.absoluteString,
                    url: url,
                    filename: url.lastPathComponent,
                    fileSize: Int64(values.fileSize ?? 0),
                    importedAt: values.contentModificationDate ?? .distantPast
                )
            }
            .sorted { $0.importedAt > $1.importedAt }
        } catch {
            throw MediaLibraryError.storageUnavailable
        }
    }
}
