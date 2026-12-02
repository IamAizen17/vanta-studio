import Foundation
import Photos

enum PhotosExportError: LocalizedError, Sendable {
    case permissionDenied
    case saveFailed
    case deleteFailed
    case assetUnavailable

    var errorDescription: String? {
        switch self {
        case .permissionDenied: return "Allow VANTA to add or remove its exports in Photos, then try again."
        case .saveFailed: return "The compressed video could not be saved to Photos."
        case .deleteFailed: return "Photos could not delete this VANTA export."
        case .assetUnavailable: return "This export is not accessible in Photos. Check VANTA's Photos permission and try again."
        }
    }
}

enum PhotosExportService {
    static func saveVideo(at url: URL) async throws -> String {
        let status = await requestAuthorization(for: .addOnly)
        guard status == .authorized else { throw PhotosExportError.permissionDenied }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            var localIdentifier: String?
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                localIdentifier = request?.placeholderForCreatedAsset?.localIdentifier
            } completionHandler: { success, error in
                guard success, let localIdentifier else {
                    continuation.resume(throwing: error ?? PhotosExportError.saveFailed)
                    return
                }
                continuation.resume(returning: localIdentifier)
            }
        }
    }

    static func deleteVideo(localIdentifier: String) async throws {
        let status = await requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw PhotosExportError.permissionDenied
        }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard assets.count > 0 else { throw PhotosExportError.assetUnavailable }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            } completionHandler: { success, error in
                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: error ?? PhotosExportError.deleteFailed)
                }
            }
        }
    }

    private static func requestAuthorization(for accessLevel: PHAccessLevel) async -> PHAuthorizationStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: accessLevel) { status in
                continuation.resume(returning: status)
            }
        }
    }
}
