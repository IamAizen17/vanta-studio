import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

struct VANTAAuthUser: Codable, Equatable {
    let id: String
    let email: String?
}

struct VANTAAuthSession: Codable, Equatable {
    let accessToken: String
    let refreshToken: String
    let tokenType: String
    let user: VANTAAuthUser
    let expiresAt: Date
}

enum VANTAAuthProvider: String {
    case google
    case apple
}

enum VANTAAuthError: LocalizedError {
    case configurationMissing
    case invalidResponse
    case requestFailed(String)
    case oauthCancelled
    case oauthCallbackInvalid
    case secureStorageUnavailable

    var errorDescription: String? {
        switch self {
        case .configurationMissing:
            return "Authentication is not configured for this build."
        case .invalidResponse:
            return "The authentication service returned an invalid response."
        case .requestFailed(let message):
            return message
        case .oauthCancelled:
            return "Sign-in was cancelled."
        case .oauthCallbackInvalid:
            return "The sign-in callback was invalid. Please try again."
        case .secureStorageUnavailable:
            return "VANTA could not securely store your session."
        }
    }
}

@MainActor
final class VANTAAuthService: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = VANTAAuthService()

    @Published private(set) var session: VANTAAuthSession?
    @Published private(set) var isLoading = false
    @Published var lastError: String?

    private let keychainService = "com.vantastudio.auth"
    private let keychainAccount = "supabase-session"
    private var oauthSession: ASWebAuthenticationSession?
    private var oauthContinuation: CheckedContinuation<VANTAAuthSession, Error>?
    private var oauthVerifier: String?

    private override init() {
        session = Self.loadSession(service: keychainService, account: keychainAccount)
        super.init()
        if session != nil {
            Task { try? await refreshIfNeeded() }
        }
    }

    var isSignedIn: Bool { session != nil }

    func signUp(email: String, password: String) async throws -> Bool {
        let payload = ["email": email.trimmingCharacters(in: .whitespacesAndNewlines), "password": password]
        let data = try await authRequest(path: "/auth/v1/signup", method: "POST", body: payload, authenticated: false)
        if let response = try? JSONDecoder().decode(AuthTokenResponse.self, from: data),
           let newSession = response.makeSession() {
            try store(newSession)
            return true
        }
        return false
    }

    func signIn(email: String, password: String) async throws {
        let payload = ["email": email.trimmingCharacters(in: .whitespacesAndNewlines), "password": password]
        let data = try await authRequest(path: "/auth/v1/token?grant_type=password", method: "POST", body: payload, authenticated: false)
        let response = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
        guard let newSession = response.makeSession() else { throw VANTAAuthError.invalidResponse }
        try store(newSession)
    }

    func sendPasswordReset(email: String) async throws {
        let emailValue = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !emailValue.isEmpty else {
            throw VANTAAuthError.requestFailed("Enter your email address first.")
        }
        _ = try await authRequest(
            path: "/auth/v1/recover?email=\(emailValue.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")",
            method: "POST",
            body: Optional<[String: String]>.none,
            authenticated: false
        )
    }

    func signOut() async throws {
        if let session {
            _ = try? await authRequest(
                path: "/auth/v1/logout",
                method: "POST",
                body: Optional<[String: String]>.none,
                authenticated: true,
                accessToken: session.accessToken
            )
        }
        clearSession()
    }

    func signIn(provider: VANTAAuthProvider) async throws {
        let configuration = try Self.configuration()
        let verifier = Self.randomVerifier()
        let challenge = Self.codeChallenge(verifier)
        oauthVerifier = verifier

        var components = URLComponents(url: configuration.supabaseURL.appending(path: "/auth/v1/authorize"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "provider", value: provider.rawValue),
            URLQueryItem(name: "redirect_to", value: "vanta://auth/callback"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "s256")
        ]
        guard let url = components?.url else { throw VANTAAuthError.configurationMissing }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<VANTAAuthSession, Error>) in
            oauthContinuation = continuation
            let browserSession = ASWebAuthenticationSession(url: url, callbackURLScheme: "vanta") { [weak self] callback, error in
                Task { @MainActor in
                    guard let self, let continuation = self.oauthContinuation else { return }
                    self.oauthContinuation = nil
                    self.oauthSession = nil
                    do {
                        if let error {
                            let nsError = error as NSError
                            throw nsError.code == ASWebAuthenticationSessionError.canceledLogin.rawValue
                                ? VANTAAuthError.oauthCancelled
                                : error
                        }
                        guard let callback,
                              let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
                                .queryItems?.first(where: { $0.name == "code" })?.value,
                              let verifier = self.oauthVerifier else {
                            throw VANTAAuthError.oauthCallbackInvalid
                        }
                        self.oauthVerifier = nil
                        let body = ["auth_code": code, "code_verifier": verifier]
                        let data = try await self.authRequest(
                            path: "/auth/v1/token?grant_type=pkce",
                            method: "POST",
                            body: body,
                            authenticated: false
                        )
                        let response = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
                        guard let newSession = response.makeSession() else { throw VANTAAuthError.invalidResponse }
                        try self.store(newSession)
                        continuation.resume(returning: newSession)
                    } catch {
                        self.oauthVerifier = nil
                        continuation.resume(throwing: error)
                    }
                }
            }
            browserSession.presentationContextProvider = self
            browserSession.prefersEphemeralWebBrowserSession = false
            oauthSession = browserSession
            if !browserSession.start() {
                oauthContinuation = nil
                oauthSession = nil
                oauthVerifier = nil
                continuation.resume(throwing: VANTAAuthError.oauthCallbackInvalid)
            }
        }
    }

    func validAccessToken() async throws -> String {
        try await refreshIfNeeded()
        guard let session else { throw VANTAAuthError.requestFailed("Sign in to continue.") }
        return session.accessToken
    }

    func refreshIfNeeded() async throws {
        guard let current = session else { return }
        guard current.expiresAt.timeIntervalSinceNow < 60 else { return }

        let body = ["refresh_token": current.refreshToken]
        let data = try await authRequest(
            path: "/auth/v1/token?grant_type=refresh_token",
            method: "POST",
            body: body,
            authenticated: false
        )
        let response = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
        guard let renewed = response.makeSession() else { throw VANTAAuthError.invalidResponse }
        try store(renewed)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? UIWindow()
    }

    private func authRequest(
        path: String,
        method: String,
        body: [String: String]?,
        authenticated: Bool,
        accessToken: String? = nil
    ) async throws -> Data {
        let configuration = try Self.configuration()
        guard let url = URL(string: path, relativeTo: configuration.supabaseURL)?.absoluteURL else {
            throw VANTAAuthError.configurationMissing
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(configuration.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        if authenticated, let token = accessToken ?? session?.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        isLoading = true
        defer { isLoading = false }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw VANTAAuthError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let payload = (try? JSONDecoder().decode(AuthErrorResponse.self, from: data))
            throw VANTAAuthError.requestFailed(payload?.message ?? payload?.msg ?? "Authentication failed (\(http.statusCode)).")
        }
        return data
    }

    private func store(_ newSession: VANTAAuthSession) throws {
        guard let data = try? JSONEncoder().encode(newSession) else { throw VANTAAuthError.invalidResponse }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else {
            throw VANTAAuthError.secureStorageUnavailable
        }
        session = newSession
        lastError = nil
    }

    private func clearSession() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
        session = nil
    }

    private static func loadSession(service: String, account: String) -> VANTAAuthSession? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(VANTAAuthSession.self, from: data)
    }

    private static func configuration() throws -> (supabaseURL: URL, anonKey: String) {
        guard let rawURL = Bundle.main.object(forInfoDictionaryKey: "VANTASupabaseURL") as? String,
              let url = URL(string: rawURL), url.scheme == "https",
              let anonKey = Bundle.main.object(forInfoDictionaryKey: "VANTASupabaseAnonKey") as? String,
              !anonKey.isEmpty else {
            throw VANTAAuthError.configurationMissing
        }
        return (url, anonKey)
    }

    private static func randomVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    private static func codeChallenge(_ verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncodedString()
    }
}

private struct AuthTokenResponse: Decodable {
    let access_token: String?
    let refresh_token: String?
    let token_type: String?
    let expires_in: Int?
    let user: VANTAAuthUser?

    func makeSession() -> VANTAAuthSession? {
        guard let access_token, let refresh_token, let user else { return nil }
        return VANTAAuthSession(
            accessToken: access_token,
            refreshToken: refresh_token,
            tokenType: token_type ?? "bearer",
            user: user,
            expiresAt: Date().addingTimeInterval(TimeInterval(expires_in ?? 3600))
        )
    }
}

private struct AuthErrorResponse: Decodable {
    let message: String?
    let msg: String?
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
