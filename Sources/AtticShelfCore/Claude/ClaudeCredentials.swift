import Foundation
import Security

public enum ClaudeCredentialsError: Error, Equatable {
    /// Claude Code has no session on this Mac.
    case notFound
    /// The keychain refused access (the user denied the prompt).
    case accessDenied
    case malformed
}

/// The Claude Code OAuth session, read from the macOS keychain.
/// Only the access token is used; the refresh token is never read, so
/// Attic Shelf can never rotate (and break) Claude Code's session.
public struct ClaudeCredentials: Equatable, Sendable {
    public static let keychainService = "Claude Code-credentials"

    public let accessToken: String
    public let expiresAt: Date?

    public init(accessToken: String, expiresAt: Date?) {
        self.accessToken = accessToken
        self.expiresAt = expiresAt
    }

    public static func parse(_ data: Data) throws -> ClaudeCredentials {
        struct Payload: Decodable {
            struct OAuth: Decodable {
                let accessToken: String
                let expiresAt: Double?
            }
            let claudeAiOauth: OAuth
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            throw ClaudeCredentialsError.malformed
        }
        let expiry = payload.claudeAiOauth.expiresAt.map { Date(timeIntervalSince1970: $0 / 1000) }
        return ClaudeCredentials(accessToken: payload.claudeAiOauth.accessToken, expiresAt: expiry)
    }

    public static func readFromKeychain() throws -> ClaudeCredentials {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw ClaudeCredentialsError.malformed }
            return try parse(data)
        case errSecItemNotFound:
            throw ClaudeCredentialsError.notFound
        default:
            throw ClaudeCredentialsError.accessDenied
        }
    }
}
