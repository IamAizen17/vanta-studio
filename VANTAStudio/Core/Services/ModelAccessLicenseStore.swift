import Combine
import CryptoKit
import Foundation
import Security

@MainActor
final class ModelAccessLicenseStore: ObservableObject {
    static let shared = ModelAccessLicenseStore()

    @Published private(set) var isValid = false
    @Published private(set) var expiresAt: Date?
    @Published private(set) var errorMessage: String?

    private let auth = AuthSessionStore.shared
    private let service = "com.vantastudio.model-license"
    private let tokenAccount = "signed-license"
    private let serverTimeAccount = "last-server-time"
    private let decoder: JSONDecoder = {
        let value = JSONDecoder()
        value.keyDecodingStrategy = .convertFromSnakeCase
        return value
    }()

    private struct LicenseResponse: Decodable {
        let license: String
    }

    private struct Claims: Decodable {
        let version: Int
        let licenseId: String
        let subject: String
        let role: String
        let issuedAt: TimeInterval
        let expiresAt: TimeInterval
        let offlineLeaseSeconds: TimeInterval
        let allowedModelIds: [String]
    }

    private init() {
        restore()
    }

    func refresh() async {
        guard auth.isSignedIn else {
            clear()
            errorMessage = "Sign in to refresh AI model access."
            return
        }
        guard let base = auth.apiBaseURL,
              let endpoint = URL(string: "/api/v1/models/license", relativeTo: base)?.absoluteURL else {
            errorMessage = "The VANTA API URL is not configured."
            return
        }

        do {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "GET"
            request.setValue("Bearer " + (try await auth.accessToken()), forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw LicenseError.serverRejected
            }
            let result = try decoder.decode(LicenseResponse.self, from: data)
            try accept(result.license)
            errorMessage = nil
        } catch {
            validateCachedLicense()
            errorMessage = error.localizedDescription
        }
    }

    func allows(modelID: String) -> Bool {
        validateCachedLicense()
        guard isValid,
              let token = readKeychain(account: tokenAccount),
              let claims = try? verify(token),
              claims.subject.caseInsensitiveCompare(auth.userID ?? "") == .orderedSame,
              claims.expiresAt > Date().timeIntervalSince1970 else {
            return false
        }
        return claims.allowedModelIds.contains(modelID)
    }

    func requireAccess(to modelID: String) throws {
        guard allows(modelID: modelID) else {
            throw LicenseError.accessDenied
        }
    }

    func clear() {
        deleteKeychain(account: tokenAccount)
        deleteKeychain(account: serverTimeAccount)
        isValid = false
        expiresAt = nil
    }

    private func accept(_ token: String) throws {
        let claims = try verify(token)
        let now = Date().timeIntervalSince1970
        guard claims.version == 1,
              claims.subject.caseInsensitiveCompare(auth.userID ?? "") == .orderedSame,
              claims.issuedAt <= now + 300,
              claims.expiresAt > now,
              claims.expiresAt - claims.issuedAt <= claims.offlineLeaseSeconds,
              claims.allowedModelIds.allSatisfy({ !$0.isEmpty }) else {
            throw LicenseError.invalidClaims
        }

        if let previous = readKeychain(account: serverTimeAccount),
           let lastServerTime = Double(previous),
           now + 300 < lastServerTime {
            throw LicenseError.clockRollback
        }

        try writeKeychain(token, account: tokenAccount)
        try writeKeychain(String(now), account: serverTimeAccount)
        expiresAt = Date(timeIntervalSince1970: claims.expiresAt)
        isValid = true
    }

    private func restore() {
        validateCachedLicense()
    }

    private func validateCachedLicense() {
        guard let token = readKeychain(account: tokenAccount),
              let claims = try? verify(token) else {
            isValid = false
            expiresAt = nil
            return
        }

        let now = Date().timeIntervalSince1970
        let lastServerTime = readKeychain(account: serverTimeAccount).flatMap(Double.init) ?? 0
        guard claims.subject.caseInsensitiveCompare(auth.userID ?? "") == .orderedSame,
              claims.expiresAt > now,
              now + 300 >= lastServerTime,
              claims.issuedAt <= now + 300 else {
            isValid = false
            expiresAt = Date(timeIntervalSince1970: claims.expiresAt)
            return
        }

        try? writeKeychain(String(max(now, lastServerTime)), account: serverTimeAccount)
        expiresAt = Date(timeIntervalSince1970: claims.expiresAt)
        isValid = true
    }

    private func verify(_ token: String) throws -> Claims {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let payload = Data(base64URL: String(parts[0])),
              let signature = Data(base64URL: String(parts[1])),
              let encodedPublicKey = Bundle.main.object(forInfoDictionaryKey: "VANTA_MODEL_LICENSE_PUBLIC_KEY") as? String,
              let publicKeyData = Data(base64Encoded: encodedPublicKey),
              publicKeyData.count == 32 else {
            throw LicenseError.invalidToken
        }

        let key = try Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData)
        guard key.isValidSignature(signature, for: Data(parts[0].utf8)) else {
            throw LicenseError.invalidSignature
        }
        return try decoder.decode(Claims.self, from: payload)
    }

    private func writeKeychain(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            attributes.forEach { insert[$0.key] = $0.value }
            let result = SecItemAdd(insert as CFDictionary, nil)
            guard result == errSecSuccess else { throw LicenseError.secureStorage }
        } else if status != errSecSuccess {
            throw LicenseError.secureStorage
        }
    }

    private func readKeychain(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func deleteKeychain(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

private enum LicenseError: LocalizedError {
    case invalidToken
    case invalidSignature
    case invalidClaims
    case clockRollback
    case accessDenied
    case serverRejected
    case secureStorage

    var errorDescription: String? {
        switch self {
        case .invalidToken: return "The model licence is malformed or its public key is not configured."
        case .invalidSignature: return "The model licence signature could not be verified."
        case .invalidClaims: return "The model licence contains invalid or expired claims."
        case .clockRollback: return "Device time moved backwards. Connect to refresh model access."
        case .accessDenied: return "Your current account licence does not permit this model."
        case .serverRejected: return "The model licence server rejected the refresh request."
        case .secureStorage: return "The model licence could not be stored securely."
        }
    }
}

private extension Data {
    init?(base64URL: String) {
        var value = base64URL
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = value.count % 4
        if remainder > 0 {
            value += String(repeating: "=", count: 4 - remainder)
        }
        self.init(base64Encoded: value)
    }
}
