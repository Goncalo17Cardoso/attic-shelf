import Foundation

/// A short notice shown in the closed island, e.g. "Charging · 80%".
public struct NotchActivity: Equatable, Sendable {
    public let symbol: String
    public let title: String
    public let detail: String?
    public let duration: TimeInterval

    public init(symbol: String, title: String, detail: String? = nil, duration: TimeInterval = 3) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.duration = duration
    }
}

/// Shows notices one after another, each for its own duration.
public struct NotchActivityQueue: Sendable {
    private var pending: [NotchActivity] = []
    private var shownSince: Date?

    public init() {}

    public var pendingCount: Int { pending.count }

    public mutating func enqueue(_ activity: NotchActivity, at date: Date) {
        if pending.dropFirst().contains(activity) || (pending.count == 1 && pending[0] == activity && shownSince == nil) { return }
        if pending.isEmpty { shownSince = date }
        pending.append(activity)
    }

    /// The notice to show at `date`, dropping the ones whose time is up.
    public mutating func current(at date: Date) -> NotchActivity? {
        while let first = pending.first, let since = shownSince, date.timeIntervalSince(since) >= first.duration {
            pending.removeFirst()
            shownSince = pending.isEmpty ? nil : since.addingTimeInterval(first.duration)
        }
        return pending.first
    }
}

/// Turns changes in the Mac's state into notices.
public enum NotchEvents {
    public static let lowBatteryPercent = 20
    public static let claudeWarningPercent = 80.0

    public static func battery(from old: BatteryState?, to new: BatteryState) -> NotchActivity? {
        guard let old else { return nil }
        let wasPowered = old.status != .onBattery
        let isPowered = new.status != .onBattery
        if !wasPowered && isPowered {
            return NotchActivity(symbol: "bolt.fill", title: "Charging", detail: "\(new.percent)%")
        }
        if wasPowered && !isPowered {
            return NotchActivity(symbol: "battery.75percent", title: "On battery", detail: "\(new.percent)%")
        }
        if !isPowered, old.percent > lowBatteryPercent, new.percent <= lowBatteryPercent {
            return NotchActivity(symbol: "battery.25percent", title: "Battery low", detail: "\(new.percent)%", duration: 5)
        }
        return nil
    }

    public static func claude(from old: ClaudeUsage?, to new: ClaudeUsage) -> NotchActivity? {
        guard let before = old?.fiveHour?.utilization, let now = new.fiveHour?.utilization else { return nil }
        if before < claudeWarningPercent, now >= claudeWarningPercent {
            return NotchActivity(symbol: "sparkle", title: "Claude session at \(Formatters.percent(now))", duration: 4)
        }
        if now + 20 < before {
            return NotchActivity(symbol: "sparkle", title: "Claude session reset")
        }
        return nil
    }
}
