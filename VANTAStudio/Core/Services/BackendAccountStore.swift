import Combine
import Foundation

struct VANTAProfile: Decodable, Identifiable {
    let id: String
    let email: String?
    let displayName: String?
    let avatarURL: String?
    let role: String
    let createdAt: String?
}

struct VANTASubscription: Decodable {
    let plan: String
    let status: String
    let currentPeriodEnd: String?
    let cancelAtPeriodEnd: Bool
}

struct VANTAUsage: Decodable {
    let usageDate: String?
    let cloudExports: Int
    let aiJobs: Int
}

struct VANTAAdminOverview: Decodable {
    struct Users: Decodable {
        let total: Int
        let newLast30Days: Int
        let usersWithUsageEventsLast30Days: Int
    }
    struct Subscriptions: Decodable {
        let active: Int
        let byPlan: [String: Int]
    }
    struct UsageEvents: Decodable {
        let total: Int
        let byType: [String: Int]
    }
    let generatedAt: String?
    let periodDays: Int?
    let users: Users
    let subscriptions: Subscriptions
    let usageEvents: UsageEvents
}

struct VANTAAdminAuditPage: Decodable {
    struct Item: Decodable, Identifiable {
        let id: Int64
        let actorUserId: String?
        let action: String
        let targetUserId: String?
        let createdAt: String
    }
    let items: [Item]
    let total: Int
    let limit: Int
    let offset: Int
}

@MainActor
final class BackendAccountStore: ObservableObject {
    static let shared = BackendAccountStore()

    @Published private(set) var profile: VANTAProfile?
    @Published private(set) var subscription: VANTASubscription?
    @Published private(set) var usage: VANTAUsage?
    @Published private(set) var adminOverview: VANTAAdminOverview?
    @Published private(set) var auditPage: VANTAAdminAuditPage?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let auth = AuthSessionStore.shared
    private let decoder: JSONDecoder = {
        let value = JSONDecoder()
        value.keyDecodingStrategy = .convertFromSnakeCase
        return value
    }()
    private let encoder: JSONEncoder = {
        let value = JSONEncoder()
        value.keyEncodingStrategy = .convertToSnakeCase
        return value
    }()

    private struct ProfileEnvelope: Decodable { let profile: VANTAProfile? }
    private struct UsageEnvelope: Decodable {
        let subscription: VANTASubscription
        let usage: VANTAUsage
    }
    private struct APIErrorEnvelope: Decodable {
        struct APIError: Decodable { let message: String }
        let error: APIError
    }
    private struct ProfilePatch: Encodable { let displayName: String }

    private init() {}

    var isAdmin: Bool { profile?.role == "admin" }

    func refresh() async {
        guard auth.isSignedIn else {
            clear()
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let profileResult: ProfileEnvelope = try await request("/api/v1/me")
            let usageResult: UsageEnvelope = try await request("/api/v1/usage")
            profile = profileResult.profile
            subscription = usageResult.subscription
            usage = usageResult.usage
            errorMessage = nil

            if profile?.role == "admin" {
                async let overview: VANTAAdminOverview = request("/api/v1/admin/overview")
                async let audit: VANTAAdminAuditPage = request("/api/v1/admin/audit?limit=25&offset=0")
                do {
                    adminOverview = try await overview
                    auditPage = try await audit
                } catch {
                    adminOverview = nil
                    auditPage = nil
                    errorMessage = error.localizedDescription
                }
            } else {
                adminOverview = nil
                auditPage = nil
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateDisplayName(_ value: String) async throws {
        let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 80 else {
            throw BackendAccountError.invalidDisplayName
        }
        let payload = try encoder.encode(ProfilePatch(displayName: name))
        let envelope: ProfileEnvelope = try await request("/api/v1/me", method: "PATCH", body: payload)
        profile = envelope.profile
    }

    func clear() {
        profile = nil
        subscription = nil
        usage = nil
        adminOverview = nil
        auditPage = nil
        errorMessage = nil
    }

    private func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: Data? = nil
    ) async throws -> T {
        guard let base = auth.apiBaseURL,
              let url = URL(string: path, relativeTo: base)?.absoluteURL else {
            throw BackendAccountError.notConfigured
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer " + (try await auth.accessToken()), forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw BackendAccountError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let message = (try? decoder.decode(APIErrorEnvelope.self, from: data).error.message)
                ?? "The account service returned HTTP \(http.statusCode)."
            throw BackendAccountError.server(message)
        }
        return try decoder.decode(T.self, from: data)
    }
}

private enum BackendAccountError: LocalizedError {
    case notConfigured
    case invalidResponse
    case invalidDisplayName
    case server(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "The VANTA API is not configured for this build."
        case .invalidResponse: return "The account service returned an invalid response."
        case .invalidDisplayName: return "Display name must contain 1 to 80 characters."
        case .server(let message): return message
        }
    }
}
