import Foundation

public enum ClaudeCredentialsError: Error, Equatable {
    /// Claude Code has no session on this Mac.
    case notFound
    /// The keychain refused access (the user denied the prompt).
    case accessDenied
    case malformed
}

/// The Claude Code OAuth session, read from the macOS keychain.
/// The refresh token is only used when the session has expired and Claude Code
/// is closed (see `ClaudeUsageStore`), and the renewed session is written back
/// so Claude Code keeps working.
public struct ClaudeCredentials: Equatable, Sendable {
    public static let keychainService = "Claude Code-credentials"

    public let accessToken: String
    public let expiresAt: Date?
    public let refreshToken: String?
    /// The keychain item exactly as stored, so a renewal can keep every other field.
    public let raw: Data

    public init(accessToken: String, expiresAt: Date?, refreshToken: String? = nil, raw: Data = Data()) {
        self.accessToken = accessToken
        self.expiresAt = expiresAt
        self.refreshToken = refreshToken
        self.raw = raw
    }

    public static func parse(_ data: Data) throws -> ClaudeCredentials {
        struct Payload: Decodable {
            struct OAuth: Decodable {
                let accessToken: String
                let refreshToken: String?
                let expiresAt: Double?
            }
            let claudeAiOauth: OAuth
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            throw ClaudeCredentialsError.malformed
        }
        let expiry = payload.claudeAiOauth.expiresAt.map { Date(timeIntervalSince1970: $0 / 1000) }
        return ClaudeCredentials(
            accessToken: payload.claudeAiOauth.accessToken,
            expiresAt: expiry,
            refreshToken: payload.claudeAiOauth.refreshToken,
            raw: data
        )
    }

    /// Returns `stored` with new tokens in `claudeAiOauth`, leaving every other field as it was.
    public static func updatingTokens(in stored: Data, accessToken: String, refreshToken: String, expiresAt: Date) throws -> Data {
        var object = (try? JSONSerialization.jsonObject(with: stored) as? [String: Any]) ?? [:]
        var oauth = object["claudeAiOauth"] as? [String: Any] ?? [:]
        oauth["accessToken"] = accessToken
        oauth["refreshToken"] = refreshToken
        oauth["expiresAt"] = Int64((expiresAt.timeIntervalSince1970 * 1000).rounded())
        object["claudeAiOauth"] = oauth
        return try JSONSerialization.data(withJSONObject: object)
    }

    /// Writes the session back with `/usr/bin/security`, keeping the item's access list.
    /// The data goes in through standard input as hex, never on the command line.
    public static func saveToKeychain(_ data: Data) throws {
        let account = try keychainAccount()
        let hex = data.map { String(format: "%02x", $0) }.joined()
        let command = "add-generic-password -U -a \"\(account)\" -s \"\(keychainService)\" -X \(hex)\n"
        let status = try runSecurity(["-i"], input: Data(command.utf8)).status
        guard status == 0 else { throw ClaudeCredentialsError.accessDenied }
    }

    /// The account name of the existing item (usually the macOS user name).
    static func keychainAccount() throws -> String {
        let result = try runSecurity(["find-generic-password", "-s", keychainService], input: nil)
        guard result.status == 0 else { throw ClaudeCredentialsError.notFound }
        let text = String(decoding: result.output, as: UTF8.self)
        guard let line = text.split(separator: "\n").first(where: { $0.contains("\"acct\"<blob>=") }),
              let start = line.range(of: "=\"")?.upperBound, line.hasSuffix("\"")
        else { return NSUserName() }
        return String(line[start..<line.index(before: line.endIndex)])
    }

    private static func runSecurity(_ arguments: [String], input: Data?) throws -> (status: Int32, output: Data) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        let inputPipe = Pipe()
        process.standardInput = input == nil ? FileHandle.nullDevice : inputPipe
        try process.run()
        if let input {
            inputPipe.fileHandleForWriting.write(input)
            try? inputPipe.fileHandleForWriting.close()
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, data)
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
