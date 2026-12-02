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
    @Published var errorMessage: String?
    @Published private(set) var statusMessage: String?

    private let library: MediaLibrary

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

    func importPhoto(_ item: PhotosPickerItem) async {
        guard !isImporting else { return }
        isImporting = true
        statusMessage = nil
        errorMessage = nil
        defer { isImporting = false }

        do {
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                throw MediaLibraryError.sourceUnavailable
            }
            defer { try? FileManager.default.removeItem(at: movie.url) }
            let imported = try await library.importFile(from: movie.url, displayFilename: "Photo Library Video.\(movie.url.pathExtension)", moveSource: true)
            insert(imported)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func importFile(_ result: Result<[URL], Error>) async {
        guard !isImporting else { return }

        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isImporting = true
            statusMessage = nil
            errorMessage = nil
            defer { isImporting = false }

            do {
                let imported = try await library.importFile(from: url)
                insert(imported)
            } catch {
                errorMessage = error.localizedDescription
            }
        case .failure(let error):
            if let cocoaError = error as? CocoaError, cocoaError.code == .userCancelled {
                return
            }
            errorMessage = error.localizedDescription
        }
    }

    private func insert(_ media: ImportedMedia) {
        recentMedia.removeAll { $0.id == media.id }
        recentMedia.insert(media, at: 0)
        statusMessage = "\(media.filename) was added to your local library."
    }
}
