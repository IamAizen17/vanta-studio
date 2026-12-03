import Combine
import CryptoKit
import Foundation

struct AIModel: Decodable, Identifiable {
    let id: String
    let displayName: String
    let feature: String
    let fileName: String
    let format: String
    let sourceFormat: String?
    let precision: String
    let scaleFactor: Int?
    let version: String
    let sizeBytes: Int64?
    let sha256: String?
    let isAvailable: Bool
    let requiresPro: Bool
    let requiresLogin: Bool
    let downloadAvailable: Bool
    let accessTier: String
    let runtimeEngine: String
}

private struct ModelCatalogResponse: Decodable {
    let models: [AIModel]
}

private struct ModelDownloadResponse: Decodable {
    let model: DownloadedModelMetadata
    let downloadURL: URL
}

private struct DownloadedModelMetadata: Decodable {
    let id: String
    let fileName: String
    let version: String
    let sizeBytes: Int64?
    let sha256: String?
    let format: String
    let sourceFormat: String?
    let runtimeEngine: String
}

private struct APIErrorResponse: Decodable {
    struct APIError: Decodable {
        let message: String
    }
    let error: APIError
}

@MainActor
final class ModelLibraryStore: ObservableObject {
    static let shared = ModelLibraryStore()

    @Published private(set) var models: [AIModel] = []
    @Published private(set) var isLoading = false
    @Published private(set) var activeDownloadID: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var statusMessage: String?

    private let auth = AuthSessionStore.shared
    private let license = ModelAccessLicenseStore.shared
    private let fileManager = FileManager.default
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private init() {}

    func refresh() async {
        guard auth.isSignedIn else {
            models = []
            errorMessage = "Sign in to access the model library."
            return
        }
        guard let endpoint = apiURL(path: "/api/v1/models") else {
            errorMessage = "The VANTA API URL is not configured for this build."
            return
        }

        isLoading = true
        defer { isLoading = false }
        await license.refresh()
        do {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "GET"
            request.setValue("Bearer " + (try await auth.accessToken()), forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            try validate(response: response, data: data)
            models = try decoder.decode(ModelCatalogResponse.self, from: data).models
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func isInstalled(_ model: AIModel) -> Bool {
        guard let url = modelURL(fileName: model.fileName) else { return false }
        return fileManager.fileExists(atPath: url.path)
    }

    func installedModelURL(modelID: String) -> URL? {
        guard let model = models.first(where: { $0.id == modelID }) else { return nil }
        return modelURL(fileName: model.fileName)
    }

    func hasModelAccess(_ model: AIModel) -> Bool {
        license.allows(modelID: model.id)
    }

    func requireInferenceAccess(modelID: String) throws {
        try license.requireAccess(to: modelID)
    }

    func download(_ model: AIModel) async {
        guard auth.isSignedIn else {
            errorMessage = "Sign in before downloading AI models."
            return
        }
        guard model.downloadAvailable else {
            errorMessage = "This model has not been published yet."
            return
        }
        guard license.allows(modelID: model.id) else {
            errorMessage = "Your current model licence does not include this model."
            return
        }
        guard activeDownloadID == nil else {
            errorMessage = "Another model download is already running."
            return
        }
        guard
            let endpoint = apiURL(path: "/api/v1/models/download"),
            let targetURL = modelURL(fileName: model.fileName)
        else {
            errorMessage = "Model storage is not configured for this build."
            return
        }

        activeDownloadID = model.id
        errorMessage = nil
        statusMessage = nil
        defer { activeDownloadID = nil }

        do {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.setValue("Bearer " + (try await auth.accessToken()), forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(["model_id": model.id])

            let (metadataData, metadataResponse) = try await URLSession.shared.data(for: request)
            try validate(response: metadataResponse, data: metadataData)
            let download = try decoder.decode(ModelDownloadResponse.self, from: metadataData)

            guard
                download.downloadURL.scheme == "https",
                let host = download.downloadURL.host,
                host.hasSuffix(".r2.cloudflarestorage.com"),
                download.downloadURL.user == nil,
                download.downloadURL.password == nil
            else {
                throw ModelLibraryError.invalidDownloadURL
            }

            guard
                download.model.id == model.id,
                download.model.fileName == model.fileName,
                download.model.version == model.version,
                download.model.sizeBytes == model.sizeBytes,
                download.model.sha256?.lowercased() == model.sha256?.lowercased(),
                download.model.format == model.format,
                download.model.sourceFormat == model.sourceFormat,
                download.model.runtimeEngine == model.runtimeEngine,
                let expectedSize = model.sizeBytes,
                expectedSize > 0,
                let checksum = model.sha256?.lowercased(),
                checksum.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil
            else {
                throw ModelLibraryError.metadataMismatch
            }

            let (temporaryURL, fileResponse) = try await URLSession.shared.download(from: download.downloadURL)
            guard let httpResponse = fileResponse as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                throw ModelLibraryError.downloadFailed
            }

            let attributes = try fileManager.attributesOfItem(atPath: temporaryURL.path)
            let actualSize = (attributes[.size] as? NSNumber)?.int64Value
            guard actualSize == expectedSize else {
                throw ModelLibraryError.sizeMismatch
            }

            let actualChecksum = try Self.sha256(of: temporaryURL)
            guard actualChecksum == checksum else {
                throw ModelLibraryError.checksumMismatch
            }

            try fileManager.createDirectory(
                at: targetURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )

            let stagedURL = targetURL.deletingLastPathComponent()
                .appendingPathComponent(UUID().uuidString + ".verified-model")
            try fileManager.moveItem(at: temporaryURL, to: stagedURL)

            if fileManager.fileExists(atPath: targetURL.path) {
                _ = try fileManager.replaceItemAt(targetURL, withItemAt: stagedURL)
            } else {
                try fileManager.moveItem(at: stagedURL, to: targetURL)
            }

            statusMessage = model.displayName + " is downloaded and verified."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func apiURL(path: String) -> URL? {
        guard let base = auth.apiBaseURL else { return nil }
        return URL(string: path, relativeTo: base)?.absoluteURL
    }

    private func modelURL(fileName: String) -> URL? {
        guard
            !fileName.isEmpty,
            fileName == URL(fileURLWithPath: fileName).lastPathComponent,
            !fileName.contains("/")
        else {
            return nil
        }
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        return support?.appendingPathComponent("VANTA/Models", isDirectory: true)
            .appendingPathComponent(fileName, isDirectory: false)
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw ModelLibraryError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            if let apiError = try? decoder.decode(APIErrorResponse.self, from: data) {
                throw ModelLibraryError.server(apiError.error.message)
            }
            throw ModelLibraryError.httpStatus(http.statusCode)
        }
    }

    private static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1024 * 1024), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

private enum ModelLibraryError: LocalizedError {
    case invalidResponse
    case invalidDownloadURL
    case metadataMismatch
    case downloadFailed
    case sizeMismatch
    case checksumMismatch
    case httpStatus(Int)
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The model service returned an invalid response."
        case .invalidDownloadURL: return "The model service returned an untrusted download address."
        case .metadataMismatch: return "The download metadata does not match the selected model version."
        case .downloadFailed: return "The model file could not be downloaded."
        case .sizeMismatch: return "The downloaded model size does not match the catalogue."
        case .checksumMismatch: return "The downloaded model failed SHA-256 verification."
        case .httpStatus(let status): return "The model service returned HTTP \(status)."
        case .server(let message): return message
        }
    }
}
