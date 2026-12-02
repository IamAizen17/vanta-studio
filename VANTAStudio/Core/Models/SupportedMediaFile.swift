import Foundation
import UniformTypeIdentifiers

enum SupportedMediaFile {
    private static let declaredVideoExtensions: Set<String> = [
        "mp4", "mov", "m4v", "avi", "mkv", "mpg", "mpeg"
    ]

    static var fileImporterContentTypes: [UTType] {
        var types: Set<UTType> = [.movie, .video, .mpeg4Movie, .quickTimeMovie]
        for fileExtension in declaredVideoExtensions {
            if let type = UTType(filenameExtension: fileExtension, conformingTo: .movie) {
                types.insert(type)
            }
        }
        return Array(types)
    }

    static func isVideoFile(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }

        let fileExtension = url.pathExtension.lowercased()
        guard !fileExtension.isEmpty else { return false }

        if let contentType = UTType(filenameExtension: fileExtension),
           contentType.conforms(to: .movie) || contentType.conforms(to: .video) {
            return true
        }

        return declaredVideoExtensions.contains(fileExtension)
    }
}
