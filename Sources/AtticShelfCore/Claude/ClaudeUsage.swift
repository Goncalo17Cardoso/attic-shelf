import Foundation

/// One rate-limit window of the Claude plan.
public struct UsageWindow: Equatable, Sendable {
    /// Percent used, 0...100 (the server can report more than 100).
    public let utilization: Double
    public let resetsAt: Date?

    public init(utilization: Double, resetsAt: Date?) {
        self.utilization = utilization
        self.resetsAt = resetsAt
    }
}

/// Usage of the Claude plan, as returned by `/api/oauth/usage`.
public struct ClaudeUsage: Equatable, Sendable {
    public let fiveHour: UsageWindow?
    public let sevenDay: UsageWindow?

    public init(fiveHour: UsageWindow?, sevenDay: UsageWindow?) {
        self.fiveHour = fiveHour
        self.sevenDay = sevenDay
    }

    public static func parse(_ data: Data) throws -> ClaudeUsage {
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        return ClaudeUsage(fiveHour: payload.fiveHour?.window, sevenDay: payload.sevenDay?.window)
    }

    private struct Payload: Decodable {
        let fiveHour: RawWindow?
        let sevenDay: RawWindow?

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }
    }

    private struct RawWindow: Decodable {
        let utilization: Double?
        let resetsAt: String?

        enum CodingKeys: String, CodingKey {
            case utilization
            case resetsAt = "resets_at"
        }

        var window: UsageWindow? {
            guard let utilization else { return nil }
            return UsageWindow(utilization: utilization, resetsAt: resetsAt.flatMap(parseDate))
        }
    }

    static func parseDate(_ text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: text) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: text)
    }
}
