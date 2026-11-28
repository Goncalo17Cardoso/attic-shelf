import Darwin

public struct SwitcherEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let pid: pid_t
    public let appName: String
    public let title: String

    public init(id: String, pid: pid_t, appName: String, title: String) {
        self.id = id
        self.pid = pid
        self.appName = appName
        self.title = title
    }
}

/// Selection state of the ⌥Tab switcher. Starts on the second entry, like ⌘Tab.
public struct SwitcherModel: Sendable {
    public var entries: [SwitcherEntry]
    public private(set) var selected: Int

    /// `reversed` (⌥⇧Tab) starts on the last entry instead of the second.
    public init(entries: [SwitcherEntry], reversed: Bool = false) {
        self.entries = entries
        if entries.count < 2 {
            self.selected = 0
        } else {
            self.selected = reversed ? entries.count - 1 : 1
        }
    }

    public var selectedEntry: SwitcherEntry? {
        entries.indices.contains(selected) ? entries[selected] : nil
    }

    public mutating func next() {
        guard !entries.isEmpty else { return }
        selected = (selected + 1) % entries.count
    }

    public mutating func previous() {
        guard !entries.isEmpty else { return }
        selected = (selected - 1 + entries.count) % entries.count
    }
}
