import Foundation
import SwiftUI
import Combine
import CoreTransferable
import PhotosUI

struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let fileExtension = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let temporaryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("vanta-\(UUID().uuidString)")
                .appendingPathExtension(fileExtension)

            try FileManager.default.copyItem(at: received.file, to: temporaryURL)
            return PickedMovie(url: temporaryURL)
        }
    }
}

@MainActor
final class MediaImportViewModel: ObservableObject {
    @Published private(set) var recentMedia: [ImportedMedia] = []
    @Published private(set) var isLoadingLibrary = true
    @Published private(set) var isImporting = false
    @Published private(set) var isCancellingImport = false
    @Published private(set) var importProgress: Double?
    @Published var errorMessage: String?
    @Published private(set) var statusMessage: String?
    @Published private(set) var selectedMediaForReview: ImportedMedia?

    private let library: MediaLibrary
    private var activeImportID: UUID?
    private var importTask: Task<Void, Never>?

    init(library: MediaLibrary = MediaLibrary()) {
        self.library = library
        Task {
            await refresh()
        }
    }

    func refresh() async {
        isLoadingLibrary = true
        defer { isLoadingLibrary = false }

        do {
            recentMedia = try await library.listImportedMedia()
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importPhoto(_ item: PhotosPickerItem) {
        guard let operationID = beginImport() else { return }

        importTask = Task { [weak self] in
            guard let self else { return }
            await performPhotoImport(item, operationID: operationID)
            finishImport(operationID)
        }
    }

    func importFile(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first, let operationID = beginImport() else { return }

            importTask = Task { [weak self] in
                guard let self else { return }
                await performFileImport(url, operationID: operationID)
                finishImport(operationID)
            }
        case .failure(let error):
            if let cocoaError = error as? CocoaError, cocoaError.code == .userCancelled {
                return
            }
            errorMessage = error.localizedDescription
        }
    }

    func importExternalFile(_ url: URL) {
        guard SupportedMediaFile.isVideoFile(url) else {
            errorMessage = "VANTA can only open supported video files."
            return
        }

        guard !isImporting else {
            errorMessage = "Another import is already running. Wait for it to finish or cancel it before opening another video."
            return
        }

        importFile(.success([url]))
    }

    func cancelImport() {
        guard isImporting, !isCancellingImport else { return }
        isCancellingImport = true
        importTask?.cancel()
    }

    private func beginImport() -> UUID? {
        guard !isImporting else { return nil }

        let operationID = UUID()
        activeImportID = operationID
        isImporting = true
        isCancellingImport = false
        importProgress = nil
        statusMessage = nil
        errorMessage = nil
        return operationID
    }

    private func finishImport(_ operationID: UUID) {
        guard activeImportID == operationID else { return }
        activeImportID = nil
        importTask = nil
        isImporting = false
        isCancellingImport = false
        importProgress = nil
    }

    private func performPhotoImport(_ item: PhotosPickerItem, operationID: UUID) async {
        do {
            try Task.checkCancellation()
            let pickedMovie = try await item.loadTransferable(type: PickedMovie.self)
            try Task.checkCancellation()
            guard let movie = pickedMovie else {
                throw MediaLibraryError.sourceUnavailable
            }
            defer { try? FileManager.default.removeItem(at: movie.url) }

            let imported = try await library.importFile(
                from: movie.url,
                displayFilename: "Photo Library Video.\(movie.url.pathExtension)",
                moveSource: true
            )
            insert(imported)
        } catch is CancellationError {
            return
        } catch {
            guard activeImportID == operationID else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func performFileImport(_ url: URL, operationID: UUID) async {
        do {
            let imported = try await library.importFile(
                from: url,
                onProgress: { [weak self] copied, total in
                    Task { @MainActor [weak self] in
                        guard let self,
                              activeImportID == operationID,
                              total > 0 else {
                            return
                        }
                        importProgress = min(1, Double(copied) / Double(total))
                    }
                }
            )
            insert(imported)
        } catch is CancellationError {
            return
        } catch {
            guard activeImportID == operationID else { return }
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ media: ImportedMedia) async {
        do {
            try await library.deleteImportedMedia(media)
            await MediaInspector.shared.removeThumbnail(for: media)
            recentMedia.removeAll { $0.id == media.id }
            statusMessage = "\(media.filename) was removed from your VANTA library."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func clearReviewRequest() {
        selectedMediaForReview = nil
    }

    private func insert(_ media: ImportedMedia) {
        recentMedia.removeAll { $0.id == media.id }
        recentMedia.insert(media, at: 0)
        selectedMediaForReview = media
        statusMessage = "\(media.filename) was added to your local library."
    }
}
