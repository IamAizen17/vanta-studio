import Foundation

struct ImportedMedia: Identifiable, Equatable {
    let id: String
    let url: URL
    let filename: String
    let fileSize: Int64
    let importedAt: Date

    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}
