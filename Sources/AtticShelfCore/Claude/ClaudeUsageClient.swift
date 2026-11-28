import Foundation

public enum ClaudeUsageError: Error, Equatable {
    case unauthorized
    case http(Int)
}

public protocol UsageFetching: Sendable {
    func fetch(token: String) async throws -> ClaudeUsage
}

/// Calls the (undocumented) endpoint Claude Code's `/usage` relies on.
/// Everything specific to that endpoint lives here.
public struct ClaudeUsageClient: UsageFetching {
    static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    public init() {}

    public func fetch(token: String) async throws -> ClaudeUsage {
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 20)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 || status == 403 { throw ClaudeUsageError.unauthorized }
        guard (200..<300).contains(status) else { throw ClaudeUsageError.http(status) }
        return try ClaudeUsage.parse(data)
    }
}
