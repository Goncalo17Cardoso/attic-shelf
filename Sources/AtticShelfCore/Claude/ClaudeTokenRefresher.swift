import Darwin
import Foundation

public struct RefreshedTokens: Equatable, Sendable {
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    static func parse(_ data: Data, now: Date, previousRefreshToken: String? = nil) throws -> RefreshedTokens {
        struct Payload: Decodable {
            let access_token: String
            let refresh_token: String?
            let expires_in: Double
        }
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        guard let refresh = payload.refresh_token ?? previousRefreshToken else { throw ClaudeCredentialsError.malformed }
        return RefreshedTokens(
            accessToken: payload.access_token,
            refreshToken: refresh,
            expiresAt: now.addingTimeInterval(payload.expires_in)
        )
    }
}

public protocol TokenRefreshing: Sendable {
    func refresh(refreshToken: String) async throws -> RefreshedTokens
}

/// Renews the session with the same (undocumented) endpoint and client id Claude Code uses.
public struct ClaudeTokenRefresher: TokenRefreshing {
    static let endpoint = URL(string: "https://platform.claude.com/v1/oauth/token")!
    static let clientID = "9d1c250a-e61b-44d9-88ed-5944d1962f5e"

    public init() {}

    public func refresh(refreshToken: String) async throws -> RefreshedTokens {
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": Self.clientID,
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ClaudeUsageError.http(status) }
        return try RefreshedTokens.parse(data, now: Date(), previousRefreshToken: refreshToken)
    }
}

/// Whether a Claude Code process is running for this user.
public enum ClaudeCodeProcess {
    public static func isRunning() -> Bool {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return false }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard filled > 0 else { return false }
        var buffer = [CChar](repeating: 0, count: 4096)
        for pid in pids.prefix(Int(filled)) where pid > 0 {
            guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { continue }
            let path = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
            let name = (path as NSString).lastPathComponent
            let arguments = name == "node" ? Self.arguments(of: pid) : []
            if matches(path: path, arguments: arguments) { return true }
        }
        return false
    }

    /// The native install runs as `…/claude/versions/<version>` (or a `claude` binary);
    /// the npm install runs `node …/@anthropic-ai/claude-code/cli.js`.
    static func matches(path: String, arguments: [String]) -> Bool {
        let name = (path as NSString).lastPathComponent
        if name == "claude" || path.contains("/claude/versions/") { return true }
        return name == "node" && arguments.contains { $0.contains("@anthropic-ai/claude-code") }
    }

    /// Command-line arguments of a process (KERN_PROCARGS2).
    private static func arguments(of pid: pid_t) -> [String] {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        var data = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &data, &size, nil, 0) == 0 else { return [] }
        let argc = data.withUnsafeBytes { $0.load(as: Int32.self) }
        var index = MemoryLayout<Int32>.size
        while index < size, data[index] != 0 { index += 1 }      // executable path
        while index < size, data[index] == 0 { index += 1 }      // padding
        var result: [String] = []
        var start = index
        while index < size, result.count < argc {
            if data[index] == 0 {
                result.append(String(decoding: data[start..<index], as: UTF8.self))
                start = index + 1
            }
            index += 1
        }
        return result
    }
}
