import Foundation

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

    /// Reads the item through `/usr/bin/security`, the tool Claude Code uses to write it.
    /// That tool is on the item's access list, so macOS doesn't ask for the login
    /// password — reading it directly would prompt again after every build of this app.
    public static func readFromKeychain() throws -> ClaudeCredentials {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", keychainService, "-w"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw ClaudeCredentialsError.accessDenied
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return try fromSecurityTool(status: process.terminationStatus, output: data)
    }

    /// Interprets the exit status and output of `security find-generic-password -w`.
    static func fromSecurityTool(status: Int32, output: Data) throws -> ClaudeCredentials {
        switch status {
        case 0: return try parse(output)
        case 44: throw ClaudeCredentialsError.notFound // errSecItemNotFound
        default: throw ClaudeCredentialsError.accessDenied
        }
    }
}
