import Combine
import CryptoKit
import Foundation
import Security
import Supabase

@MainActor
final class AuthSessionStore: ObservableObject {
    static let shared = AuthSessionStore()

    static let callbackURL = URL(string: "vanta://auth-callback")!

    @Published private(set) var isSignedIn = false
    @Published private(set) var email: String?
    @Published private(set) var userID: String?
    @Published private(set) var isConfigured = false
    @Published private(set) var configurationMessage: String?
    @Published private(set) var isPasswordRecoveryPending = false

    private let client: SupabaseClient?

    private init() {
        let values = Bundle.main
        let rawURL = values.object(forInfoDictionaryKey: "VANTA_SUPABASE_URL") as? String ?? ""
        let anonKey = values.object(forInfoDictionaryKey: "VANTA_SUPABASE_ANON_KEY") as? String ?? ""

        guard
            let url = URL(string: rawURL),
            url.scheme == "https",
            !anonKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            client = nil
            configurationMessage = "Authentication is not configured for this build."
            return
        }

        client = SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
        isConfigured = true
    }

    var apiBaseURL: URL? {
        let value = Bundle.main.object(forInfoDictionaryKey: "VANTA_API_BASE_URL") as? String ?? ""
        guard
            let url = URL(string: value),
            url.scheme == "https",
            url.host != nil
        else {
            return nil
        }
        return url
    }

    func refreshSessionState() async {
        guard let client else {
            isSignedIn = false
            email = nil
            userID = nil
            ModelAccessLicenseStore.shared.clear()
            BackendAccountStore.shared.clear()
            return
        }

        do {
            let session = try await client.auth.session
            isSignedIn = true
            email = session.user.email
            userID = session.user.id.uuidString.lowercased()
        } catch {
            isSignedIn = false
            email = nil
            userID = nil
            ModelAccessLicenseStore.shared.clear()
            BackendAccountStore.shared.clear()
        }
    }

    func accessToken() async throws -> String {
        guard let client else {
            throw AuthSessionError.notConfigured
        }
        let session = try await client.auth.session
        return session.accessToken
    }

    func signIn(email: String, password: String) async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.signIn(email: email, password: password)
        await refreshSessionState()
    }

    func signUp(email: String, password: String) async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.signUp(email: email, password: password, redirectTo: Self.callbackURL)
        await refreshSessionState()
    }

    func signInWithGoogle() async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.signInWithOAuth(
            provider: .google,
            redirectTo: Self.callbackURL
        )
        await refreshSessionState()
    }

    func signInWithApple(idToken: String, nonce: String) async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(
                provider: .apple,
                idToken: idToken,
                nonce: nonce
            )
        )
        await refreshSessionState()
    }

    func handleRedirect(_ url: URL) async {
        guard let client, url.scheme == Self.callbackURL.scheme else { return }
        do {
            _ = try await client.auth.session(from: url)
            await refreshSessionState()
            isPasswordRecoveryPending = UserDefaults.standard.bool(forKey: "vanta.auth.passwordRecoveryPending")
        } catch {
            configurationMessage = error.localizedDescription
        }
    }

    func resetPassword(email: String) async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.resetPasswordForEmail(email, redirectTo: Self.callbackURL)
        UserDefaults.standard.set(true, forKey: "vanta.auth.passwordRecoveryPending")
    }

    func updatePassword(_ password: String) async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.update(user: UserAttributes(password: password))
        UserDefaults.standard.removeObject(forKey: "vanta.auth.passwordRecoveryPending")
        isPasswordRecoveryPending = false
    }

    func signOut() async throws {
        guard let client else { throw AuthSessionError.notConfigured }
        try await client.auth.signOut()
        isSignedIn = false
        email = nil
        userID = nil
        ModelAccessLicenseStore.shared.clear()
        BackendAccountStore.shared.clear()
        UserDefaults.standard.removeObject(forKey: "vanta.auth.passwordRecoveryPending")
        isPasswordRecoveryPending = false
    }

    static func makeNonce(length: Int = 32) -> String {
        precondition(length > 0)
        let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else {
            return UUID().uuidString.replacingOccurrences(of: "-", with: "")
        }
        return String(bytes.map { alphabet[Int($0) % alphabet.count] })
    }

    static func hashedNonce(_ nonce: String) -> String {
        SHA256.hash(data: Data(nonce.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}

enum AuthSessionError: LocalizedError {
    case notConfigured

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Authentication is not configured. Add the Supabase project URL and publishable key to the app build settings."
        }
    }
}
