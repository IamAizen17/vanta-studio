import SwiftUI

private enum StorageDeleteTarget: Identifiable {
    case library(ImportedMedia)
    case export(NOVAExportRecord)
    case photos(NOVAExportRecord)

    var id: String {
        switch self {
        case .library(let media): return "library-\(media.id)"
        case .export(let record): return "export-\(record.id)"
        case .photos(let record): return "photos-\(record.id)"
        }
    }

    var title: String {
        switch self {
        case .library: return "Delete imported copy?"
        case .export: return "Delete VANTA export?"
        case .photos: return "Delete Gallery video?"
        }
    }

    var message: String {
        switch self {
        case .library:
            return "Only the copy stored inside VANTA will be deleted. The original in Photos or Files will remain untouched."
        case .export:
            return "This removes the VANTA export file. A copy already saved in Photos will remain there."
        case .photos:
            return "This permanently deletes the VANTA-created video from your Photos library. The VANTA export file will remain available."
        }
    }

    var buttonTitle: String {
        switch self {
        case .library: return "Delete VANTA Copy"
        case .export: return "Delete Export File"
        case .photos: return "Delete from Photos"
        }
    }
}

@MainActor
private final class StorageManagementViewModel: ObservableObject {
    @Published private(set) var importedMedia: [ImportedMedia] = []
    @Published private(set) var exports: [NOVAExportRecord] = []
    @Published private(set) var isLoading = true
    @Published var errorMessage: String?

    private let library = MediaLibrary()
    private let history = NOVAExportHistoryStore.shared

    var libraryBytes: Int64 {
        importedMedia.reduce(Int64(0)) { $0 + $1.fileSize }
    }

    var exportBytes: Int64 {
        exports.reduce(Int64(0)) { total, record in
            guard let url = record.outputURL,
                  FileManager.default.fileExists(atPath: url.path) else { return total }
            return total + record.outputBytes
        }
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            importedMedia = try await library.listImportedMedia()
            exports = try await history.records()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ target: StorageDeleteTarget) async {
        do {
            switch target {
            case .library(let media):
                try await library.deleteImportedMedia(media)
                await MediaInspector.shared.removeThumbnail(for: media)
            case .export(let record):
                try await history.removeLocalExport(id: record.id)
            case .photos(let record):
                guard let identifier = record.photosAssetLocalIdentifier else { return }
                try await PhotosExportService.deleteVideo(localIdentifier: identifier)
                try await history.removePhotosReference(id: record.id)
            }
            await refresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct StorageManagementView: View {
    @StateObject private var model = StorageManagementViewModel()
    @State private var deleteTarget: StorageDeleteTarget?

    var body: some View {
        Group {
            if model.isLoading {
                ProgressView("Calculating storage…")
                    .tint(VANTATheme.cyan)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    Section("Storage Used by VANTA") {
                        LabeledContent("Imported library", value: ByteCountFormatter.string(fromByteCount: model.libraryBytes, countStyle: .file))
                        LabeledContent("Export files", value: ByteCountFormatter.string(fromByteCount: model.exportBytes, countStyle: .file))
                        LabeledContent("Total managed files", value: ByteCountFormatter.string(fromByteCount: model.libraryBytes + model.exportBytes, countStyle: .file))
                        Text("Photos Gallery storage is managed by iOS and is not included in VANTA's local storage total.")
                            .font(.system(size: 11))
                            .foregroundStyle(VANTATheme.textTertiary)
                    }

                    Section("Imported Library") {
                        if model.importedMedia.isEmpty {
                            Text("No imported files")
                                .foregroundStyle(VANTATheme.textTertiary)
                        } else {
                            ForEach(model.importedMedia) { media in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(media.filename)
                                            .font(.system(size: 12, weight: .semibold))
                                            .lineLimit(1)
                                        Text(media.formattedFileSize)
                                            .font(.system(size: 10))
                                            .foregroundStyle(VANTATheme.textTertiary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        deleteTarget = .library(media)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .accessibilityLabel("Delete \(media.filename) from VANTA")
                                }
                            }
                        }
                    }

                    Section("VANTA Exports") {
                        let localExports = model.exports.filter { record in
                            record.outputURL.map { FileManager.default.fileExists(atPath: $0.path) } == true
                        }
                        if localExports.isEmpty {
                            Text("No local exports")
                                .foregroundStyle(VANTATheme.textTertiary)
                        } else {
                            ForEach(localExports) { record in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.outputFilename)
                                            .font(.system(size: 12, weight: .semibold))
                                            .lineLimit(1)
                                        Text(ByteCountFormatter.string(fromByteCount: record.outputBytes, countStyle: .file))
                                            .font(.system(size: 10))
                                            .foregroundStyle(VANTATheme.textTertiary)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        deleteTarget = .export(record)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .accessibilityLabel("Delete \(record.outputFilename) from VANTA")
                                }
                            }
                        }
                    }

                    Section("Photos Gallery Exports") {
                        let photosExports = model.exports.filter { $0.isSavedToPhotos }
                        if photosExports.isEmpty {
                            Text("No VANTA exports saved in Photos")
                                .foregroundStyle(VANTATheme.textTertiary)
                        } else {
                            ForEach(photosExports) { record in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.outputFilename)
                                            .font(.system(size: 12, weight: .semibold))
                                            .lineLimit(1)
                                        Text("Saved in Photos")
                                            .font(.system(size: 10))
                                            .foregroundStyle(VANTATheme.teal)
                                    }
                                    Spacer()
                                    Button(role: .destructive) {
                                        deleteTarget = .photos(record)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .accessibilityLabel("Delete \(record.outputFilename) from Photos")
                                }
                            }
                        }
                    }

                    if let errorMessage = model.errorMessage {
                        Section {
                            Text(errorMessage)
                                .font(.system(size: 12))
                                .foregroundStyle(VANTATheme.coral)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable { await model.refresh() }
            }
        }
        .background(VANTATheme.background.ignoresSafeArea())
        .navigationTitle("Storage Management")
        .navigationBarTitleDisplayMode(.inline)
        .preference(key: RootNavigationDepthKey.self, value: 1)
        .task { await model.refresh() }
        .confirmationDialog(
            deleteTarget?.title ?? "Delete item?",
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = deleteTarget {
                Button(target.buttonTitle, role: .destructive) {
                    Task {
                        await model.delete(target)
                        deleteTarget = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text(deleteTarget?.message ?? "")
        }
    }
}
